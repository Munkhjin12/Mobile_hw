import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shatarplus/data/cloud.dart';
import 'package:shatarplus/chess/position.dart';

// Run against an isolated local Supabase stack, with email confirmations off.
void main() {
  final key = Platform.environment['LOCAL_ANON_KEY'] ?? '';
  test(
    'Auth, quota, RLS, Plus, matchmaking, Realtime, server moves and Elo',
    () async {
      final clients = List.generate(
        2,
        (_) => SupabaseClient(
          'http://127.0.0.1:54321',
          key,
          authOptions: AuthClientOptions(pkceAsyncStorage: _TestStorage()),
        ),
      );
      final random = math.Random.secure();
      final ids = <String>[];
      try {
        for (var i = 0; i < 2; i++) {
          final client = clients[i],
              suffix =
                  '${DateTime.now().microsecondsSinceEpoch}-${random.nextInt(999999)}',
              email = 'flutter-$suffix@example.test',
              pw = 'Shatar-$suffix!';
          final sign = await client.auth.signUp(
            email: email,
            password: pw,
            data: {'username': 'Туршилт $i'},
          );
          expect(sign.session, isNotNull);
          ids.add(sign.user!.id);
          await client.auth.signOut();
          await client.auth.signInWithPassword(email: email, password: pw);
          expect(
            (await client.from('profiles').select('rating').single())['rating'],
            1200,
          );
        }
        final a = clients.first, b = clients.last;
        final tickets = await Future.wait(
          List.generate(4, (_) => quota(a, 'puzzle')),
        );
        expect(
          tickets.where((r) => r['allowed'] == true).map((r) => r['remaining']),
          unorderedEquals([2, 1, 0]),
        );
        expect(tickets.where((r) => r['allowed'] == false).length, 1);
        final id = tickets.firstWhere((r) => r['allowed'])['ticket'];
        final state = await a.rpc(
          'puzzle_state',
          params: {'attempt': id, 'show_hint': true},
        );
        expect(state['hint'], isNotNull);
        Position.replay(strings(state['played']), state['fen']);
        expect(await b.rpc('puzzle_state', params: {'attempt': id}), isNull);
        expect(
          (await a.rpc(
            'puzzle_move',
            params: {'attempt': id, 'expected_cursor': 1, 'move_uci': 'a1a1'},
          ))['status'],
          'failed',
        );
        final failed = await a.rpc('puzzle_state', params: {'attempt': id});
        final undone = await a.rpc(
          'puzzle_turn',
          params: {'attempt': id, 'expected_revision': failed['revision']},
        );
        expect(undone['id'], id);
        expect(undone['status'], 'active');
        expect(undone['played'], state['played']);
        expect(undone['revision'], failed['revision'] + 1);
        expect((await quota(a, 'puzzle'))['allowed'], false);
        final analysis = await quota(a, 'analysis');
        expect(analysis['remaining'], 0);
        expect((await quota(a, 'analysis'))['allowed'], false);
        await a
            .from('analyses')
            .update({
              'report': {
                'line': ['e2e4'],
              },
            })
            .eq('id', analysis['ticket']);
        await a.rpc('activate_plus');
        expect((await quota(a, 'analysis'))['remaining'], isNull);
        expect(await a.rpc('join_queue', params: {'seconds': 300}), isNull);
        final gid = await b.rpc('join_queue', params: {'seconds': 300});
        expect(gid, isA<String>());
        expect(await a.rpc('join_queue', params: {'seconds': 300}), gid);
        Future<Json> snap() => a.rpc('game_snapshot', params: {'gid': gid});
        final initial = await snap(),
            whiteIndex = ids.indexOf(initial['game']['white_id']);
        final white = clients[whiteIndex], black = clients[1 - whiteIndex];
        final subscribed = Completer<void>(), changed = Completer<void>();
        final channel = black
            .channel('game:$gid')
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'games',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'id',
                value: gid,
              ),
              callback: (p) {
                if (p.newRecord['ply'] == 1 && !changed.isCompleted) {
                  changed.complete();
                }
              },
            )
            .onSystemEvents((event) {
              if (event['extension'] == 'postgres_changes' &&
                  event['status'] == 'ok' &&
                  !subscribed.isCompleted) {
                subscribed.complete();
              }
            })
            .subscribe((status, error) {
              if (status == RealtimeSubscribeStatus.channelError &&
                  !subscribed.isCompleted) {
                subscribed.completeError(
                  StateError('Realtime channel: $error'),
                );
              }
            });
        await subscribed.future.timeout(const Duration(seconds: 25));
        final legal = await white.functions.invoke(
          'play-move',
          body: {'gid': gid, 'uci': 'e2e4', 'ply': 0},
        );
        expect(legal.status, 200);
        await changed.future.timeout(const Duration(seconds: 10));
        expect((await snap())['line'], ['e2e4']);
        await black.rpc(
          'game_action',
          params: {'gid': gid, 'action': 'resign'},
        );
        expect((await snap())['game']['winner'], 'w');
        expect(
          (await white.from('profiles').select('rating').single())['rating'],
          1216,
        );
        expect(
          (await black.from('profiles').select('rating').single())['rating'],
          1184,
        );
        await black.removeChannel(channel);
      } finally {
        for (final db in clients) {
          await db.dispose();
        }
      }
    },
    skip: key.isEmpty ? 'LOCAL_ANON_KEY тохируулна уу' : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

class _TestStorage implements GotrueAsyncStorage {
  final items = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => items[key];
  @override
  Future<void> setItem({required String key, required String value}) async {
    items[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    items.remove(key);
  }
}
