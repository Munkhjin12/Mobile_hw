// position.dart — хөлгийн байрлал ба нүүдлийн түүх.
import 'package:chess/chess.dart' as c;

// ───── БЛОК: Туслах функцууд ─────
/// Нүүдлийг "e2e4", дэвшвэл "e7e8q" хэлбэрт оруулна.
String uci(c.Move m) =>
    m.fromAlgebraic + m.toAlgebraic + (m.promotion?.name ?? '');

/// Цагаан бол 'w', хар бол 'b'.
String colorCode(c.Color side) => side == c.Color.WHITE ? 'w' : 'b';

// ───── БЛОК: Хөлгийн байрлал ─────
// Дүрэм шалгах ажлыг chess багц хийнэ, энд нүүдлийн түүхийг хадгална.
class Position {
  final c.Chess game;
  final List<String> line = []; // нүүдлүүд UCI-аар: e2e4
  final List<String> notation = []; // нүүдлүүд SAN-аар: Nf3
  // ───── БЛОК: Шинэ байрлал үүсгэх ─────
  Position([String fen = c.Chess.DEFAULT_POSITION]) : game = c.Chess() {
    if (!game.load(fen)) throw const FormatException('fen');
  }
  // ───── БЛОК: Нүүдлүүдийг дараалан тоглуулж байрлал гаргах ─────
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
  // ───── БЛОК: Нүүдлийн шинэ жагсаалтад хүргэх ─────
  // Зөвхөн нэмэгдсэн нүүдлийг тоглоно. Жагсаалт зөрсөн бол эхнээс нь босгоно.
  Position follow(List<String> moves) {
    for (var i = 0; i < line.length; i++) {
      if (i >= moves.length || moves[i] != line[i]) {
        return Position.replay(moves);
      }
    }
    moves.skip(line.length).toList().forEach(play);
    return this;
  }

  // ───── БЛОК: Нүүх (дүрмийн бус бол алдаа шиднэ) ─────
  void play(String input) {
    final move = game.generate_moves().firstWhere(
      (m) => uci(m) == input,
      orElse: () => throw FormatException('uci', input),
    );
    notation.add(game.move_to_san(move));
    game.make_move(move);
    line.add(input);
  }

  // ───── БЛОК: Сүүлийн нүүдлийг буцаах ─────
  void undo() {
    if (line.isEmpty) return;
    game.undo_move();
    notation.removeLast();
    line.removeLast();
  }

  // ───── БЛОК: Өрөг дууссан шалтгаан (дуусаагүй бол null) ─────
  String? get ending {
    if (game.in_checkmate) return 'mate';
    if (game.in_stalemate) return 'stalemate';
    if (game.insufficient_material) return 'material';
    if (game.half_moves >= 100) return 'fifty';
    if (game.in_threefold_repetition) return 'repetition';
    return null;
  }
}
