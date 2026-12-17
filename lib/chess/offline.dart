// offline.dart — компьютертэй тоглох өргийн логик. Дэлгэц нь ui/offline_game.dart.
import 'package:flutter/foundation.dart';
import 'package:chess/chess.dart' as c;
import 'engine.dart';
import 'position.dart';

// ───── БЛОК: Компьютерийн нүүдэл сонгох функцийн төрөл ─────
typedef Computer = Future<String?> Function(Map<String, dynamic>);

// ───── БЛОК: Компьютертэй тоглох өргийн логик ─────
// Өөрчлөгдөх бүрдээ notifyListeners() дуудаж дэлгэцийг шинэчилнэ.
class Offline extends ChangeNotifier {
  final Computer computer;
  Offline({Computer? computer}) : computer = computer ?? _think;

  // Вебт compute нь дэлгэцтэй нэг урсгалд ажилладаг. Эхлээд хүний нүүдлийг
  // зуруулахын тулд түр хүлээнэ.
  static Future<String?> _think(Map<String, dynamic> input) async {
    if (kIsWeb) await Future<void>.delayed(const Duration(milliseconds: 50));
    return compute(chooseMove, input);
  }

  Position pos = Position();
  bool started = false, thinking = false, engineError = false;
  c.Color human = c.Color.WHITE;
  int level = 2, _generation = 0;
  String? reason, winner;
  bool get myTurn => started && reason == null && pos.game.turn == human;
  bool get canUndo => pos.line.length > (human == c.Color.WHITE ? 0 : 1);
  // ───── БЛОК: Шинэ өрөг эхлүүлэх ─────
  void start(c.Color side, int difficulty) {
    _generation++;
    pos = Position();
    human = side;
    level = difficulty;
    started = true;
    thinking = false;
    reason = null;
    winner = null;
    engineError = false;
    _changed();
  }

  // ───── БЛОК: Хүний нүүдэл ─────
  void move(String raw) {
    if (!myTurn) return;
    pos.play(raw);
    _changed();
  }

  // ───── БЛОК: Нүүдэл бүрийн дараа дууссан эсэхийг шалгах ─────
  void _changed() {
    reason = pos.ending;
    winner = reason == 'mate'
        ? colorCode(c.Chess.swap_color(pos.game.turn))
        : null;
    notifyListeners();
    if (reason == null && !myTurn) reply();
  }

  // ───── БЛОК: Компьютерийн хариу нүүдэл ─────
  // _generation нь буцаасан, шинээр эхэлсэн өрөгт хоцорсон хариу орохоос сэргийлнэ.
  Future<void> reply() async {
    if (thinking || myTurn || reason != null) return;
    final generation = ++_generation;
    thinking = true;
    engineError = false;
    notifyListeners();
    try {
      final answer = await computer({
        'moves': [...pos.line],
        'level': level,
      });
      if (generation != _generation) return;
      thinking = false;
      if (answer != null) pos.play(answer);
      _changed();
    } catch (_) {
      if (generation == _generation) {
        thinking = false;
        engineError = true;
        notifyListeners();
      }
    }
  }

  // ───── БЛОК: Буцаах (хүний ээлж болтол буцаана) ─────
  void undo() {
    if (!canUndo) return;
    _generation++;
    thinking = false;
    engineError = false;
    do {
      pos.undo();
    } while (pos.line.isNotEmpty && pos.game.turn != human);
    _changed();
  }

  // ───── БЛОК: Бууж өгөх ─────
  void resign() {
    if (reason != null) return;
    _generation++;
    thinking = false;
    reason = 'resign';
    winner = colorCode(c.Chess.swap_color(human));
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}
