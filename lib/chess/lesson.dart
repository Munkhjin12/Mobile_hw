import 'package:chess/chess.dart' as c;
import 'position.dart';

class Drill {
  final String moves;
  final List<String> prompts;
  final String takeaway;
  const Drill(this.moves, this.prompts, this.takeaway);
}

class OpeningLesson {
  final String title, theme, setup, mistake;
  final int? videoSecond;
  final Drill attack, defense;
  const OpeningLesson(
    this.title,
    this.theme,
    this.videoSecond,
    this.setup,
    this.mistake,
    this.attack,
    this.defense,
  );
}

class LessonRun {
  final OpeningLesson lesson;
  final bool defend;
  final Position pos = Position();
  final List<String> _line = [];
  final List<String> _san = [];
  int index = 0;
  late final bool black;
  late final int startPly;
  Drill get drill => defend ? lesson.defense : lesson.attack;
  bool get done => index == _line.length;
  int get step => index ~/ 2;
  String get expected => _line[index];
  String get expectedSan => _san[index];
  LessonRun(this.lesson, {required this.defend}) {
    final parser = c.Chess();
    String parse(String san) {
      if (!parser.move(san)) throw FormatException('Invalid lesson move', san);
      return uci(parser.history.last.move);
    }

    final setup = [...lesson.setup.split(' '), if (!defend) lesson.mistake];
    for (final s in setup) {
      pos.play(parse(s));
    }
    startPly = pos.line.length;
    black = pos.game.turn == c.Color.BLACK;
    for (final s in drill.moves.split(' ')) {
      _line.add(parse(s));
      _san.add(s);
    }
  }
  bool play(String move) {
    if (done || move != expected) return false;
    pos.play(_line[index++]);
    if (!done) pos.play(_line[index++]);
    return true;
  }

  void undo() {
    if (index == 0) return;
    final plies = index.isOdd ? 1 : 2;
    for (var i = 0; i < plies; i++) {
      pos.undo();
      index--;
    }
  }
}
