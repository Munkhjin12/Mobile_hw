import 'package:flutter/foundation.dart';
import 'package:chess/chess.dart' as c;
import 'engine.dart';
import 'position.dart';

typedef Computer = Future<String?> Function(Map<String, dynamic>);

class Offline extends ChangeNotifier {
  final Computer computer;
  Offline({Computer? computer})
    : computer = computer ?? ((input) => compute(chooseMove, input));
  Position pos = Position();
  bool started = false, thinking = false, engineError = false;
  c.Color human = c.Color.WHITE;
  int level = 2, _generation = 0;
  String? reason, winner;
  bool get myTurn => started && reason == null && pos.game.turn == human;
  bool get canUndo => pos.line.length > (human == c.Color.WHITE ? 0 : 1);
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

  void move(String raw) {
    if (!myTurn) return;
    pos.play(raw);
    _changed();
  }

  void _changed() {
    reason = pos.ending;
    winner = reason == 'mate'
        ? colorCode(c.Chess.swap_color(pos.game.turn))
        : null;
    notifyListeners();
    if (reason == null && !myTurn) reply();
  }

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
