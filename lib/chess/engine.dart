// engine.dart — компьютер тоглогчийн "тархи".
import 'dart:math' as math;
import 'package:chess/chess.dart' as c;
import 'position.dart';

// ───── БЛОК: Тохиргоо ─────
// Түвшин 1–5 хэдэн нүүдэл гүн бодох вэ.
const depths = [1, 1, 2, 3, 4];
const _mate = 100000;
const _inf = 1000000;
// Дүрсний үнэ: хүү, морь, тэмээ, тэрэг, бэрс, ноён.
const _value = [100, 320, 330, 500, 900, 0];

// ───── БЛОК: Байрлалыг үнэлэх ─────
// Дүрсний үнэ дээр төвд ойр, урагшилсан байдлын оноог нэмнэ.
int _evaluate(c.Chess game) {
  var score = 0;
  for (var rank = 0; rank < 8; rank++) {
    for (var file = 0; file < 8; file++) {
      final piece = game.board[rank * 16 + file];
      if (piece == null) continue;
      final white = piece.color == c.Color.WHITE;
      final center = 7 - ((3.5 - file).abs() + (3.5 - rank).abs()).toInt();
      final advance = white ? 6 - rank : rank - 1;
      final bonus = switch (piece.type.name) {
        'p' => 6 * advance + 4 * center,
        'n' || 'b' => 8 * center,
        'k' => -4 * center,
        _ => 2 * center,
      };
      score += (white ? 1 : -1) * (_value[piece.type.shift] + bonus);
    }
  }
  return game.turn == c.Color.WHITE ? score : -score;
}

// ───── БЛОК: Нүүдлийг эрэмбэлэх ─────
// Идэх, дэвших нүүдлийг түрүүлж үзвэл хайлт хурдан болно.
int _order(c.Move m) =>
    (m.captured == null
        ? 0
        : 10 * _value[m.captured!.shift] - _value[m.piece.shift]) +
    (m.promotion == null ? 0 : _value[m.promotion!.shift]);
String _key(c.Chess game) => game.fen.split(' ').take(4).join(' ');

// ───── БЛОК: Нүүдлийн мод хайх (negamax, alpha-beta) ─────
class _Search {
  final c.Chess game = c.Chess();
  final counts = <String, int>{};
  _Search(Map<String, dynamic> data) {
    if (!game.load(data['fen'] as String? ?? c.Chess.DEFAULT_POSITION)) {
      throw const FormatException('fen');
    }
    counts[_key(game)] = 1;
    for (final raw in (data['moves'] as List?) ?? const []) {
      game.make_move(game.generate_moves().firstWhere((m) => uci(m) == raw));
      counts.update(_key(game), (n) => n + 1, ifAbsent: () => 1);
    }
  }
  int score(c.Move move, int depth, int alpha, int beta, int ply) {
    game.make_move(move);
    final key = _key(game);
    final count = counts.update(key, (n) => n + 1, ifAbsent: () => 1);
    try {
      final legal = game.generate_moves();
      if (legal.isEmpty) return game.in_check ? _mate - ply : 0;
      if (count >= 3 || game.half_moves >= 100 || game.insufficient_material) {
        return 0;
      }
      if (depth == 0) return -_evaluate(game);
      legal.sort((a, b) => _order(b).compareTo(_order(a)));
      var best = -_inf;
      var lower = -beta;
      for (final reply in legal) {
        final result = score(reply, depth - 1, lower, -alpha, ply + 1);
        best = math.max(best, result);
        lower = math.max(lower, result);
        if (lower >= -alpha) break;
      }
      return -best;
    } finally {
      if (count == 1) {
        counts.remove(key);
      } else {
        counts[key] = count - 1;
      }
      game.undo_move();
    }
  }
}

// Serializable input and output allow the UI to run this function in an isolate.
// ───── БЛОК: Компьютерийн нүүдлийг сонгох ─────
// 1-р түвшин заримдаа санамсаргүй нүүнэ.
String? chooseMove(Map<String, dynamic> input) {
  final search = _Search(input), game = search.game;
  if (game.game_over) return null;
  final moves = game.generate_moves()
    ..sort((a, b) => _order(b).compareTo(_order(a)));
  final level = input['level'] as int,
      random = math.Random(input['seed'] as int?);
  if (level == 1 && random.nextBool()) {
    return uci(moves[random.nextInt(moves.length)]);
  }
  var best = -_inf;
  c.Move? selected;
  for (final m in moves) {
    final value = search.score(m, depths[level - 1] - 1, best, _inf, 1);
    if (value > best) {
      best = value;
      selected = m;
    }
  }
  return selected == null ? null : uci(selected);
}

// ───── БЛОК: Алдсан оноогоор нүүдлийг ангилах ─────
String classify(int loss) => loss == 0
    ? 'best'
    : loss <= 40
    ? 'good'
    : loss <= 100
    ? 'inaccuracy'
    : loss <= 250
    ? 'mistake'
    : 'blunder';

// ───── БЛОК: Шинжилгээнд нэг нүүдлийг үнэлэх ─────
Map<String, dynamic> analyzePly(Map<String, dynamic> input) {
  final search = _Search(input), game = search.game;
  final legal = game.generate_moves();
  final played = legal.firstWhere((m) => uci(m) == input['played']);
  var best = -_inf, actual = -_inf;
  late c.Move bestMove;
  for (final m in legal) {
    final value = search.score(m, 1, -_inf, _inf, 1);
    if (value > best) {
      best = value;
      bestMove = m;
    }
    if (uci(m) == uci(played)) actual = value;
  }
  return {
    'ply': game.history.length + 1,
    'san': game.move_to_san(played),
    'best': game.move_to_san(bestMove),
    'whiteScore': actual * (game.turn == c.Color.WHITE ? 1 : -1),
    'loss': best - actual,
    'grade': classify(best - actual),
  };
}
