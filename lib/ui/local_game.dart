import 'package:chess/chess.dart' as c;
import 'package:flutter/material.dart';
import '../chess/position.dart';
import '../mn.dart';
import 'board.dart';
import 'common.dart';

/// Нэг төхөөрөмж дээр хоёр хүн ээлжлэн тоглох горим. Сервер, бүртгэл шаардахгүй.
class LocalGameScreen extends StatefulWidget {
  const LocalGameScreen({super.key});
  @override
  State<LocalGameScreen> createState() => _LocalGameState();
}

class _LocalGameState extends State<LocalGameScreen> {
  Position pos = Position();
  bool autoFlip = false, flipped = false;
  bool resigned = false;
  String? resignedSide;

  bool get whiteTurn => pos.game.turn == c.Color.WHITE;
  String? get ending => resigned ? 'resign' : pos.ending;
  bool get blackView => autoFlip ? !whiteTurn : flipped;

  String get status {
    final end = ending;
    if (end == null) {
      final turn = whiteTurn ? Mn.whiteToMove : Mn.blackToMove;
      return pos.game.in_check ? '${Mn.check} · $turn' : turn;
    }
    if (end == 'resign') {
      return '${resignedSide == 'w' ? Mn.blackWins : Mn.whiteWins} · ${Mn.reasons[end]}';
    }
    if (end == 'mate') {
      return '${whiteTurn ? Mn.blackWins : Mn.whiteWins} · ${Mn.reasons[end]}';
    }
    return '${Mn.draw} · ${Mn.reasons[end]}';
  }

  void move(String m) => setState(() => pos.play(m));

  void undo() => setState(() {
    if (resigned) {
      resigned = false;
      resignedSide = null;
    } else {
      pos.undo();
    }
  });

  Future<void> restart() async {
    if (ending == null &&
        pos.line.isNotEmpty &&
        !await confirm(context, Mn.replace, Mn.newGame)) {
      return;
    }
    setState(() {
      pos = Position();
      resigned = false;
      resignedSide = null;
    });
  }

  Future<void> resign() async {
    if (!await confirm(context, Mn.resignConfirm, Mn.resign) || !mounted) {
      return;
    }
    setState(() {
      resigned = true;
      resignedSide = whiteTurn ? 'w' : 'b';
    });
  }

  @override
  Widget build(BuildContext context) {
    final over = ending != null;
    final top = blackView ? Mn.white : Mn.black;
    final bottom = blackView ? Mn.black : Mn.white;
    return Scaffold(
      appBar: AppBar(title: const Text(Mn.passPlay)),
      body: Body(flush: true, [
        inset(
          PlayerStrip(
            name: top,
            detail: Mn.player,
            white: blackView,
            active: !over && whiteTurn == blackView,
          ),
        ),
        const SizedBox(height: 10),
        MoveStrip(pos),
        Board(pos, black: blackView, onMove: over ? null : move),
        const SizedBox(height: 10),
        inset(
          PlayerStrip(
            name: bottom,
            detail: status,
            white: !blackView,
            active: !over && whiteTurn != blackView,
          ),
        ),
        inset(
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(Mn.flipEachTurn),
            value: autoFlip,
            onChanged: (v) => setState(() => autoFlip = v),
          ),
        ),
        inset(
          GameActionBar([
            GameAction(Icons.flag_outlined, Mn.resign, over ? null : resign),
            GameAction(
              Icons.undo,
              Mn.undo,
              pos.line.isEmpty && !resigned ? null : undo,
            ),
            GameAction(
              Icons.swap_vert,
              Mn.flipBoard,
              autoFlip ? null : () => setState(() => flipped = !flipped),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        inset(
          OutlinedButton(onPressed: restart, child: const Text(Mn.newGame)),
        ),
      ]),
    );
  }
}
