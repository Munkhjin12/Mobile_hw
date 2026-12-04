import 'dart:async';
import 'dart:io';
import 'package:chess/chess.dart' as c;
import 'package:flutter_test/flutter_test.dart';
import 'package:shatarplus/chess/engine.dart';
import 'package:shatarplus/chess/position.dart';
import 'package:shatarplus/chess/offline.dart';
import 'package:shatarplus/ui/online.dart';

void main() {
  test('All five levels return legal moves', () {
    const fen = '8/8/7k/8/8/3K4/4P3/8 w - - 0 1';
    final moves = Position(fen).game.generate_moves().map(uci).toSet();
    expect(depths, [1, 1, 2, 3, 4]);
    for (var l = 1; l <= 5; l++) {
      expect(moves, contains(chooseMove({'level': l, 'fen': fen, 'seed': 2})));
    }
  });
  test('Finds immediate mate and respects terminal draws', () {
    const fen = '7k/5Q2/6K1/8/8/8/8/8 w - - 0 1';
    final p = Position(fen)..play(chooseMove({'fen': fen, 'level': 2})!);
    expect(p.ending, 'mate');
    expect(chooseMove({'fen': p.game.fen, 'level': 3}), isNull);
    final cycle = ['g1f3', 'g8f6', 'f3g1', 'f6g8'];
    expect(Position.replay([...cycle, ...cycle]).ending, 'repetition');
  });
  test('Castling, en passant and four promotion choices', () {
    final castle = Position('r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1')
      ..play('e1g1');
    expect(castle.game.get('f1')!.type, c.Chess.ROOK);
    final pass = Position.replay(['e2e4', 'd7d5', 'e4e5', 'f7f5', 'e5f6']);
    expect(pass.game.get('f5'), isNull);
    for (final piece in 'qrbn'.split('')) {
      expect(
        (Position(
          '7k/P7/8/8/8/8/7p/3K4 w - - 0 1',
        )..play('a7a8$piece')).game.get('a8')!.type.name,
        piece,
      );
    }
  });
  test('Undo invalidates an outstanding CPU move', () async {
    final pending = Completer<String?>();
    final m = Offline(computer: (_) => pending.future);
    m.start(c.Color.WHITE, 3);
    m.move('e2e4');
    expect(m.thinking, isTrue);
    m.undo();
    pending.complete('e7e5');
    await Future<void>.delayed(Duration.zero);
    expect(m.pos.line, isEmpty);
    expect(m.myTurn, isTrue);
    m.dispose();
  });
  test('Analysis grades and authoritative clock display', () {
    expect([0, 40, 100, 250, 251].map(classify), [
      'best',
      'good',
      'inaccuracy',
      'mistake',
      'blunder',
    ]);
    final row = analyzePly({'moves': <String>[], 'played': 'e2e4'});
    expect(row['san'], 'e4');
    expect(row['loss'], greaterThanOrEqualTo(0));
    final g = {
      'white_ms': 300000,
      'black_ms': 290001,
      'turn': 'w',
      'turn_started_at': '2020-01-01T00:00:00Z',
      'finished_at': null,
    };
    final now = DateTime.utc(2020, 1, 1, 0, 0, 3);
    expect(remainingMs(g, 'w', now), 297000);
    expect(remainingMs(g, 'b', now), 290001);
    expect(clockLabel(1), '0:01');
  });
  test('All 500 Lichess puzzles replay legally in Dart', () {
    final rows = RegExp(
      r"^\('[^']+','([^']+)',ARRAY\[([^\]]+)\]",
      multiLine: true,
    ).allMatches(File('supabase/seed.sql').readAsStringSync()).toList();
    expect(rows.length, 500);
    for (final r in rows) {
      final line = r.group(2)!.replaceAll("'", "").split(',');
      final pos = Position.replay(line, r.group(1)!);
      expect(pos.line.length, line.length);
    }
  });
}
