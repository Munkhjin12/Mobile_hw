import 'package:chess/chess.dart' as c;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../chess/position.dart';
import '../mn.dart';
import 'common.dart';

class PieceIcon extends StatelessWidget {
  final String side, type;
  final double? size;
  const PieceIcon(this.side, this.type, {this.size, super.key});
  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/pieces/$side$type.svg',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}

class Board extends StatefulWidget {
  final Position pos;
  final bool black;
  final String? hint;
  final ValueChanged<String>? onMove;
  const Board(
    this.pos, {
    this.black = false,
    this.hint,
    this.onMove,
    super.key,
  });
  @override
  State<Board> createState() => _BoardState();
}

class _BoardState extends State<Board> {
  String? from;
  List<c.Move> options = [];
  String? selectionFen;
  Future<void> tap(String square) async {
    final pos = widget.pos, fen = pos.game.fen;
    if (selectionFen != fen) {
      from = null;
      options = [];
    }
    final matches = options.where((m) => m.toAlgebraic == square).toList();
    if (matches.isNotEmpty) {
      var chosen = matches.first;
      if (matches.length > 1) {
        final choice = await showDialog<c.Move>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: const Text(Mn.promotion),
            children: matches
                .map(
                  (m) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, m),
                    child: Row(
                      children: [
                        PieceIcon(
                          colorCode(m.color),
                          m.promotion!.name,
                          size: 36,
                        ),
                        Text(Mn.pieces[m.promotion!.name]!),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        );
        if (!mounted || widget.pos.game.fen != fen || choice == null) return;
        chosen = choice;
      }
      setState(() {
        from = null;
        options = [];
      });
      widget.onMove?.call(uci(chosen));
      return;
    }
    final own = pos.game.get(square)?.color == pos.game.turn;
    setState(() {
      from = own && from != square ? square : null;
      selectionFen = fen;
      options = from == null ? [] : pos.game.generate_moves({'square': square});
    });
  }

  @override
  Widget build(BuildContext context) {
    final pos = widget.pos,
        game = pos.game,
        fen = game.fen,
        last = pos.line.lastOrNull;
    final active = selectionFen == fen && widget.onMove != null;
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Column(
          children: List.generate(
            8,
            (y) => Expanded(
              child: Row(
                children: List.generate(8, (x) {
                  final file = widget.black ? 7 - x : x,
                      rank = widget.black ? y + 1 : 8 - y;
                  final square =
                          String.fromCharCode(97 + file) + rank.toString(),
                      p = game.get(square);
                  final dark = (file + rank).isOdd,
                      chosen = active && square == from,
                      target =
                          active && options.any((m) => m.toAlgebraic == square);
                  final recent =
                      last != null &&
                      (last.substring(0, 2) == square ||
                          last.substring(2, 4) == square);
                  final bg = chosen || widget.hint == square
                      ? const Color(0xffe8c76e)
                      : recent
                      ? (dark
                            ? const Color(0xffa8b86e)
                            : const Color(0xffdce3a5))
                      : (dark
                            ? const Color(0xff829973)
                            : const Color(0xffeae2c7));
                  final coord = TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: dark
                        ? const Color(0xff24392b)
                        : const Color(0xff566951),
                  );
                  return Expanded(
                    child: Semantics(
                      label:
                          '$square ${p == null ? '' : Mn.pieces[p.type.name]}',
                      button: true,
                      selected: chosen,
                      child: GestureDetector(
                        key: ValueKey('square-$square'),
                        onTap: widget.onMove == null ? null : () => tap(square),
                        child: ColoredBox(
                          color: bg,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (x == 0)
                                Positioned(
                                  left: 2,
                                  top: 0,
                                  child: Text('$rank', style: coord),
                                ),
                              if (y == 7)
                                Positioned(
                                  right: 2,
                                  bottom: 0,
                                  child: Text(square[0], style: coord),
                                ),
                              if (p != null)
                                Padding(
                                  padding: const EdgeInsets.all(3),
                                  child: PieceIcon(
                                    colorCode(p.color),
                                    p.type.name,
                                  ),
                                ),
                              if (target)
                                Center(
                                  child: FractionallySizedBox(
                                    widthFactor: p == null ? 0.24 : 0.85,
                                    heightFactor: p == null ? 0.24 : 0.85,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: p == null
                                            ? Colors.black26
                                            : null,
                                        border: p == null
                                            ? null
                                            : Border.all(
                                                color: Colors.black38,
                                                width: 3,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MoveSummary extends StatelessWidget {
  final Position pos;
  const MoveSummary(this.pos, {super.key});
  @override
  Widget build(BuildContext context) {
    final captures = pos.game.history.where((s) => s.move.captured != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        gap,
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('${Mn.captured}  '),
            if (captures.isEmpty) const Text('—'),
            ...captures.map(
              (s) => PieceIcon(
                colorCode(c.Chess.swap_color(s.move.color)),
                s.move.captured!.name,
                size: 23,
              ),
            ),
          ],
        ),
        gap,
        Text(Mn.moves, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        SelectableText(
          pos.line.isEmpty
              ? Mn.noMoves
              : [
                  for (var i = 0; i < pos.notation.length; i++)
                    if (i.isEven)
                      '${i ~/ 2 + 1}. ${pos.notation[i]} ${i + 1 < pos.notation.length ? pos.notation[i + 1] : ''}',
                ].join('    '),
        ),
      ],
    );
  }
}
