import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shatarplus/data/cloud.dart';
import 'package:shatarplus/chess/position.dart';
import 'support/local_supabase.dart';

// Run against an isolated local Supabase stack, with email confirmations off.
void main() {
  test(
    'Freemium + admin-approved Premium, auth, RLS, matchmaking, Realtime, server moves and Elo',
    () async {
      final users = <LocalUser>[];
      try {
        for (var i = 0; i < 2; i++) {
          final u = await createUser('Туршилт $i');
          users.add(u);
          await u.db.auth.signOut();
          await u.db.auth.signInWithPassword(
            email: u.email,
            password: u.password,
          );
          expect(
            (await u.db.from('profiles').select('rating').single())['rating'],
            1200,
          );
        }
        // Админ данс тоглож чадахгүй тул хүсэлтийг тусдаа админ батална.
        users.add(await createUser('Туршилт админ', admin: true));
        final clients = [users[0].db, users[1].db], reviewer = users[2].db;
        final ids = [for (final u in users) u.id];
        final a = clients.first, b = clients.last;
        // Freemium: a free account starts with 5 puzzles for the day.
        final free = await quota(a, 'puzzle');
        expect(free['allowed'], true);
        expect(free['remaining'], 4);
        for (final (i, db) in clients.indexed) {
          final request = await db.rpc(
            'request_payment',
            params: {'transfer_reference': 'local-${ids[i]}'},
          );
          await reviewer.rpc(
            'review_payment',
            params: {
              'request_id': request,
              'approve': true,
              'expires_at': DateTime.now()
                  .toUtc()
                  .add(const Duration(days: 1))
                  .toIso8601String(),
            },
          );
        }
        final tickets = await Future.wait(
          List.generate(4, (_) => quota(a, 'puzzle')),
        );
        // Зэрэг ирсэн хүсэлтүүд нэг оролдлогыг буцаана.
        expect(
          tickets.every((t) => t['allowed'] && t['remaining'] == null),
          true,
        );
        expect(tickets.map((t) => t['ticket']).toSet(), {free['ticket']});
        final id = tickets.first['ticket'];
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
        expect((await quota(a, 'puzzle'))['allowed'], true);
        final analysis = await quota(a, 'analysis');
        expect(analysis['remaining'], isNull);
        expect((await quota(a, 'analysis'))['allowed'], true);
        await a
            .from('analyses')
            .update({
              'report': {
                'line': ['e2e4'],
              },
            })
            .eq('id', analysis['ticket']);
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
        await removeUsers(users);
      }
    },
    skip: localKey.isEmpty ? 'LOCAL_ANON_KEY тохируулна уу' : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
