import 'package:chess/chess.dart' as c;

String uci(c.Move m) =>
    m.fromAlgebraic + m.toAlgebraic + (m.promotion?.name ?? '');
String colorCode(c.Color side) => side == c.Color.WHITE ? 'w' : 'b';

class Position {
  final c.Chess game;
  final List<String> line = [];
  final List<String> notation = [];
  Position([String fen = c.Chess.DEFAULT_POSITION]) : game = c.Chess() {
    if (!game.load(fen)) throw const FormatException('fen');
  }
  factory Position.replay(
    Iterable<String> moves, [
    String fen = c.Chess.DEFAULT_POSITION,
  ]) {
    final pos = Position(fen);
    for (final move in moves) {
      pos.play(move);
    }
    return pos;
  }
  void play(String input) {
    final move = game.generate_moves().firstWhere(
      (m) => uci(m) == input,
      orElse: () => throw FormatException('uci', input),
    );
    notation.add(game.move_to_san(move));
    game.make_move(move);
    line.add(input);
  }

  void undo() {
    if (line.isEmpty) return;
    game.undo_move();
    notation.removeLast();
    line.removeLast();
  }

  String? get ending {
    if (game.in_checkmate) return 'mate';
    if (game.in_stalemate) return 'stalemate';
    if (game.insufficient_material) return 'material';
    if (game.half_moves >= 100) return 'fifty';
    if (game.in_threefold_repetition) return 'repetition';
    return null;
  }
}
