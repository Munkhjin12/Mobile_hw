import 'package:flutter_test/flutter_test.dart';
import 'package:shatarplus/data/cloud.dart';
import 'package:shatarplus/mn.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'support/local_supabase.dart';

// Локал Supabase дээр хоёр тоглогч, нэг админаар ажиллана: scripts/test_cloud.py
void main() {
  final skip = localKey.isEmpty ? 'LOCAL_ANON_KEY тохируулна уу' : false;
  const timeout = Timeout(Duration(minutes: 2));
  final users = <LocalUser>[];
  late LocalUser a, b, admin;

  setUpAll(() async {
    if (localKey.isEmpty) return;
    users.add(a = await createUser('Өлзий-Орших'));
    users.add(b = await createUser('ӨЛЗИЙБАТ'));
    users.add(admin = await createUser('Өлзий админ', admin: true));
  });
  tearDownAll(() => removeUsers(users));

  Future<Json> open(SupabaseClient db, [int? n]) async => Json.from(
    (await db.rpc('open_puzzle', params: {'puzzle_number': n}) as List).single
        as Map,
  );

  /// Хариуг зөвхөн локал сангаас postgres эрхээр уншиж бодлогыг бодно.
  Future<Json> solve(SupabaseClient db, String ticket) async {
    var s = Json.from(
      await db.rpc('puzzle_state', params: {'attempt': ticket}) as Map,
    );
    final moves = (await psql(
      "select array_to_string(moves,' ') from public.puzzles where number=${s['number']}",
    )).split(' ');
    while (s['status'] != 'solved') {
      s = Json.from(
        await db.rpc(
              'puzzle_turn',
              params: {
                'attempt': ticket,
                'expected_revision': s['revision'],
                'move_uci': moves[(s['played'] as List).length],
              },
            )
            as Map,
      );
      expect(s['status'], isNot('failed'));
    }
    return s;
  }

  Matcher fails(String text) =>
      throwsA(predicate((e) => message(e!) == text, text));

  test(
    'Ordered puzzles: lock, resume, quota and progress',
    () async {
      Future<Json> path(SupabaseClient db) async =>
          Json.from(await db.rpc('puzzle_path') as Map);
      var p = await path(a.db);
      expect(p['next'], 1);
      expect(p['remaining'], 5);
      expect((p['items'] as List).length, greaterThanOrEqualTo(500));
      expect((p['items'] as List).first.keys, {'number', 'rating', 'state'});
      await expectLater(
        a.db.from('puzzles').select(),
        throwsA(isA<PostgrestException>()),
      );
      await expectLater(open(a.db, 2), fails(Mn.puzzleLocked));

      // Зэрэг нээсэн ч нэг оролдлого, нэг эрх.
      final same = await Future.wait(List.generate(4, (_) => open(a.db, 1)));
      expect(same.map((t) => t['ticket']).toSet().length, 1);
      expect(same.map((t) => t['remaining']).toSet(), {4});

      // Апп дахин асах: шинэ client-аар нэвтэрч ижил оролдлогыг үргэлжлүүлнэ.
      final again = localClient();
      await again.auth.signInWithPassword(email: a.email, password: a.password);
      expect((await open(again, 1))['ticket'], same.first['ticket']);
      await again.dispose();

      for (var n = 1; n <= 5; n++) {
        final t = await open(a.db);
        expect(t['remaining'], 5 - n);
        expect((await solve(a.db, t['ticket']))['number'], n);
      }
      final empty = await open(a.db);
      expect(empty['allowed'], false);
      expect(empty['ticket'], isNull);
      p = await path(a.db);
      expect(p['next'], 6);
      expect(p['remaining'], 0);

      // Бодсоныг давтаж буцаахад ахиц хэвээр.
      final replay = await open(a.db, 3);
      expect(replay['allowed'], true);
      expect((await path(a.db))['next'], 6);
      expect((await path(b.db))['next'], 1);
    },
    skip: skip,
    timeout: timeout,
  );

  test(
    'Only an admin can save a legal puzzle, once',
    () async {
      const puzzle = {
        'fen': '6k1/5ppp/8/8/8/8/r4PPP/1R4K1 b - - 0 1',
        'line': ['a2a8', 'b1a1'],
        'rating': 910,
        'themes': ['мад', 'test-fixture'],
      };
      Future<Json> save(SupabaseClient db, [Json change = const {}]) async {
        final r = await db.functions.invoke(
          'add-puzzle',
          body: {...puzzle, ...change},
        );
        return Json.from(r.data as Map);
      }

      final last = int.parse(
        await psql('select max(number) from public.puzzles'),
      );
      try {
        await expectLater(save(a.db), fails(Mn.forbidden));
        await expectLater(
          a.db.rpc(
            'admin_add_puzzle',
            params: {
              'position_fen': 'x',
              'line': ['a2a8', 'b1a1'],
              'difficulty': 1,
              'tags': <String>[],
            },
          ),
          throwsA(isA<PostgrestException>()),
        );
        await expectLater(
          save(admin.db, {
            'line': ['a2a8', 'b1h7'],
          }),
          fails(Mn.invalidLine),
        );
        await expectLater(
          save(admin.db, {'fen': '8/8/8/8/8/8/8/K7 w - - 0 1'}),
          fails(Mn.invalidPosition),
        );
        // Давхар дарсан хоёр хүсэлтээс нэг л мөр үүснэ.
        final results = await Future.wait([save(admin.db), save(admin.db)]);
        expect(results.map((r) => r['number']).toSet(), {last + 1});
        expect(results.where((r) => r['created'] == true).length, 1);
      } finally {
        await psql(
          "delete from public.puzzles where number>$last and 'test-fixture'=any(themes)",
        );
      }
    },
    skip: skip,
    timeout: timeout,
  );

  test(
    'is_admin is readable only for the signed-in account',
    () async {
      Future<List<Json>> rows(SupabaseClient db) =>
          db.from('profiles').select('id,is_admin');
      expect(await rows(a.db), [
        {'id': a.id, 'is_admin': false},
      ]);
      expect((await rows(admin.db)).single['is_admin'], true);
      await expectLater(a.db.rpc('admin_stats'), fails(Mn.forbidden));
      await expectLater(a.db.rpc('admin_members'), fails(Mn.forbidden));
      expect(await admin.db.rpc('admin_stats'), hasLength(1));
    },
    skip: skip,
    timeout: timeout,
  );

  test(
    'Find by ID and Cyrillic name, request, accept, remove',
    () async {
      Future<String> code(LocalUser u) async => (await u.db
          .from('profiles')
          .select('player_code')
          .single())['player_code'];
      Future<List<Json>> find(String q, bool byCode) async => List<Json>.from(
        await a.db.rpc('find_players', params: {'query': q, 'by_code': byCode}),
      );
      Future<List<String>> relations(LocalUser u) async => [
        for (final r in await u.db.rpc<List<dynamic>>('friend_list'))
          r['relation'],
      ];
      final ca = await code(a), cb = await code(b);
      final exact = await find(cb.toLowerCase(), true);
      expect(exact.single, {
        'username': 'ӨЛЗИЙБАТ',
        'player_code': cb,
        'rating': 1200,
      });
      final byName = (await find('өлзий', false)).map((p) => p['player_code']);
      expect(byName, contains(cb));
      expect(byName, isNot(contains(ca)));
      expect(byName, isNot(contains(await code(admin))));

      Future<dynamic> request(LocalUser from, String to) =>
          from.db.rpc('friend_request', params: {'code': to});
      await expectLater(request(a, ca), fails(Mn.selfRequest));
      expect(await request(a, cb), 'pending');
      await expectLater(request(a, cb), fails(Mn.alreadyRequested));
      expect(await relations(a), ['outgoing']);
      expect(await relations(b), ['incoming']);
      await a.db.rpc('friend_cancel', params: {'code': cb});
      expect(await relations(b), isEmpty);

      // Хоёр талаас яг зэрэг илгээхэд нэг найзын мөр үлдэнэ.
      final both = await Future.wait([request(a, cb), request(b, ca)]);
      expect(both.toSet(), {'pending', 'accepted'});
      expect(await relations(a), ['friend']);
      expect(await relations(b), ['friend']);
      await b.db.rpc('friend_remove', params: {'code': ca});
      expect(await relations(a), isEmpty);

      await request(b, ca);
      await a.db.rpc('friend_respond', params: {'code': cb, 'accept': true});
      expect(await relations(b), ['friend']);
    },
    skip: skip,
    timeout: timeout,
  );

  test(
    'Friends agree on a time, play unrated and keep their ratings',
    () async {
      Future<String> code(LocalUser u) async => (await u.db
          .from('profiles')
          .select('player_code')
          .single())['player_code'];
      final ca = await code(a), cb = await code(b);
      final known = await a.db.rpc<List<dynamic>>('friend_list');
      if (known.isEmpty) {
        await a.db.rpc('friend_request', params: {'code': cb});
        await b.db.rpc('friend_respond', params: {'code': ca, 'accept': true});
      }
      Future<dynamic> invite(LocalUser from, String to, int minutes) => from.db
          .rpc('friend_challenge', params: {'code': to, 'minutes': minutes});

      expect(await invite(a, cb, 15), isNull);
      final inbox = await b.db.rpc<List<dynamic>>('challenge_inbox');
      expect(inbox.single['minutes'], 15);
      // Давхар дарсан ч нэг л өрөг эхэлнэ.
      final started = await Future.wait([
        for (var i = 0; i < 2; i++)
          b.db.rpc('challenge_accept', params: {'code': ca, 'minutes': 15}),
      ]);
      expect(started.toSet(), hasLength(1));
      final gid = started.first as String;
      final state = await a.db.rpc('challenge_state', params: {'code': cb});
      expect(state, {'status': 'game', 'game': gid});
      await expectLater(invite(a, cb, 5), fails(Mn.inGame));

      final g = await a.db.from('games').select().eq('id', gid).single();
      expect(g['control'], 900);
      final white = g['white_id'] == a.id ? a : b;
      await white.db.functions.invoke(
        'play-move',
        body: {'gid': gid, 'uci': 'e2e4', 'ply': 0},
      );
      await b.db.rpc('game_action', params: {'gid': gid, 'action': 'resign'});
      final end = await a.db.from('games').select().eq('id', gid).single();
      expect(end['ply'], 1);
      expect(end['reason'], 'resign');
      expect(end['rating_delta'], isNull);
      for (final u in [a, b]) {
        final me = await u.db.from('profiles').select('rating').single();
        expect(me['rating'], 1200);
      }
    },
    skip: skip,
    timeout: timeout,
  );
}
