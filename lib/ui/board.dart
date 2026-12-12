import 'package:chess/chess.dart' as c;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../chess/position.dart';
import '../mn.dart';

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

  /// Өрсөлдөгчийн ээлжинд урьдчилан нүүдэл (premove) тавих. [premoveSide] нь
  /// тоглогчийн тал ('w' эсвэл 'b'), [premove] нь хадгалсан нүүдэл (uci).
  final String? premoveSide, premove;
  final ValueChanged<String?>? onPremove;
  const Board(
    this.pos, {
    this.black = false,
    this.hint,
    this.onMove,
    this.premoveSide,
    this.premove,
    this.onPremove,
    super.key,
  });
  @override
  State<Board> createState() => _BoardState();
}

class _BoardState extends State<Board> {
  String? from;
  List<c.Move> options = [];
  String? selectionFen;
  List<String> premoveTargets = [];

  /// Тоглогчийн ээлж болсон гэж үзээд [square]-ийн боломжит нүүдлүүд.
  /// Өрсөлдөгч хараахан нүүгээгүй тул шалгалт сул, ээлж ирэхэд дахин шалгана.
  List<String> reachable(String square) {
    final fields = widget.pos.game.fen.split(' ');
    fields[1] = widget.premoveSide!;
    fields[3] = '-';
    final probe = c.Chess();
    if (!probe.load(fields.join(' '))) return [];
    return probe
        .generate_moves({'square': square, 'legal': false})
        .map((m) => m.toAlgebraic)
        .toSet()
        .toList();
  }

  void premoveTap(String square) {
    final game = widget.pos.game, side = widget.premoveSide!;
    final piece = game.get(square);
    final own = piece != null && colorCode(piece.color) == side;
    if (widget.premove != null) widget.onPremove!(null);
    if (from != null && from != square && premoveTargets.contains(square)) {
      final moving = game.get(from!);
      final lastRank = square[1] == (side == 'w' ? '8' : '1');
      final promo = moving?.type == c.PieceType.PAWN && lastRank ? 'q' : '';
      widget.onPremove!('$from$square$promo');
      setState(() {
        from = null;
        premoveTargets = [];
      });
      return;
    }
    setState(() {
      from = own && from != square ? square : null;
      premoveTargets = from == null ? [] : reachable(square);
    });
  }

  Future<void> tap(String square) async {
    if (widget.onMove == null && widget.onPremove != null) {
      return premoveTap(square);
    }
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
    final premoving = widget.onMove == null && widget.onPremove != null;
    final pre = widget.premove;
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
                      chosen = (active || premoving) && square == from,
                      target = premoving
                          ? premoveTargets.contains(square)
                          : active &&
                                options.any((m) => m.toAlgebraic == square);
                  final queued =
                      pre != null &&
                      (pre.substring(0, 2) == square ||
                          pre.substring(2, 4) == square);
                  final recent =
                      last != null &&
                      (last.substring(0, 2) == square ||
                          last.substring(2, 4) == square);
                  final bg = queued
                      ? (dark
                            ? const Color(0xffc0645a)
                            : const Color(0xffe08a7e))
                      : chosen || widget.hint == square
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
                        onTap: widget.onMove == null && widget.onPremove == null
                            ? null
                            : () => tap(square),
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

class PlayerStrip extends StatelessWidget {
  final String name;
  final String detail;
  final bool white;
  final bool active;
  final String? clock;
  final int? rating;
  const PlayerStrip({
    required this.name,
    this.rating,
    required this.detail,
    required this.white,
    required this.active,
    this.clock,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: PieceIcon(white ? 'w' : 'b', 'k', size: 29),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rating == null ? name : '$name ($rating)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(detail, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        if (clock != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: active ? colors.primary : colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              clock!,
              style: TextStyle(
                fontFeatures: const [FontFeature.tabularFigures()],
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: active ? colors.onPrimary : colors.onSurface,
              ),
            ),
          ),
      ],
    );
  }
}

/// chess.com маягийн хэвтээ нүүдлийн мөр: "1. e4 e5 2. Nf3 …", сүүлийн нүүдэл тод.
class MoveStrip extends StatefulWidget {
  final Position pos;
  const MoveStrip(this.pos, {super.key});
  @override
  State<MoveStrip> createState() => _MoveStripState();
}

class _MoveStripState extends State<MoveStrip> {
  final scroll = ScrollController();
  int shown = 0;

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notation = widget.pos.notation;
    if (notation.length != shown) {
      shown = notation.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) {
          scroll.jumpTo(scroll.position.maxScrollExtent);
        }
      });
    }
    final colors = Theme.of(context).colorScheme;
    final small = Theme.of(context).textTheme.bodySmall;
    return Container(
      height: 40,
      color: colors.surfaceContainerLow,
      alignment: Alignment.centerLeft,
      child: notation.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Text(Mn.noMoves),
            )
          : ListView(
              controller: scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                for (var i = 0; i < notation.length; i++) ...[
                  if (i.isEven)
                    Center(child: Text('${i ~/ 2 + 1}. ', style: small)),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Text(
                        notation[i],
                        style: TextStyle(
                          fontWeight: i == notation.length - 1
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class GameAction {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const GameAction(this.icon, this.label, this.onTap);
}

/// Хөлгийн доорх icon бүхий үйлдлийн мөр.
class GameActionBar extends StatelessWidget {
  final List<GameAction> actions;
  const GameActionBar(this.actions, {super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (final a in actions)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: a.onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      a.icon,
                      color: a.onTap == null
                          ? colors.onSurface.withValues(alpha: 0.38)
                          : colors.onSurface,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      a.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: a.onTap == null
                            ? colors.onSurface.withValues(alpha: 0.38)
                            : colors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Өрөг дууссаны дараах дүнгийн цонх (рейтингийн өөрчлөлттэй).
Future<bool?> showResult(
  BuildContext context, {
  required String title,
  required String reason,
  int? delta,
  bool rated = false,
  required String primary,
  required String secondary,
}) {
  final colors = Theme.of(context).colorScheme;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        title,
        style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
          fontFamily: 'Noto Serif',
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(reason),
          const SizedBox(height: 8),
          if (!rated || delta != null)
            Text(
              delta == null
                  ? Mn.offlineResult
                  : delta > 0
                  ? '+$delta'
                  : delta < 0
                  ? '−${-delta}'
                  : '±0',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: delta == null
                    ? colors.primary
                    : delta > 0
                    ? const Color(0xff2e7d32)
                    : delta < 0
                    ? colors.error
                    : colors.onSurface,
              ),
            ),
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(secondary),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(primary),
        ),
      ],
    ),
  );
}
