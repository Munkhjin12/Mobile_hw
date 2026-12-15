// ╔══════════════════════════════════════════════════════════════════╗
// ║ board.dart — шатрын хөлөг ба тоглолтын нийтлэг блокууд           ║
// ║                                                                  ║
// ║ Board: хөлөг          PlayerStrip: тоглогчийн мөр, цаг           ║
// ║ MoveStrip: нүүдлийн түүх   GameActionBar: доод товчнууд          ║
// ║ showResult: дүнгийн цонх                                         ║
// ║ Бүгд бие даасан тул аль ч дэлгэцэд хуулж тавихад ажиллана.       ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:chess/chess.dart' as c;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../chess/position.dart';
import '../mn.dart';
import 'common.dart';

// ───── БЛОК: Нэг дүрсний зураг ─────
// Ж: PieceIcon('w', 'q', size: 36) — цагаан бэрс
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

// ───── БЛОК: Шатрын хөлөг ─────
// Ж: Board(pos, onMove: (m) => setState(() => pos.play(m)))
class Board extends StatefulWidget {
  final Position pos; // байрлал
  final bool black; // харын талаас харах эсэх
  final String? hint; // санамжаар тодруулах нүд
  final ValueChanged<String>? onMove; // null бол нүүж болохгүй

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
  // ───── ӨНГӨ: хөлөг ─────
  // "Light" нь цайвар нүд, "Dark" нь бараан нүдний өнгө.
  static const squareLight = Color(0xffeae2c7); // энгийн нүд
  static const squareDark = Color(0xff829973);
  static const lastMoveLight = Color(0xffdce3a5); // сүүлийн нүүдэл
  static const lastMoveDark = Color(0xffa8b86e);
  static const premoveLight = Color(0xffe08a7e); // урьдчилсан нүүдэл
  static const premoveDark = Color(0xffc0645a);
  static const selectedColor = Color(0xffe8c76e); // сонгосон нүд ба санамж
  static const coordOnLight = Color(0xff566951); // a–h, 1–8 бичиг
  static const coordOnDark = Color(0xff24392b);
  static const dotColor = Colors.black26; // очиж болох хоосон нүдний цэг
  static const ringColor = Colors.black38; // идэж болох дүрсний цагираг

  // ───── БЛОК: Төлөв ─────
  String? from; // сонгосон нүд
  List<c.Move> options = []; // сонгосон дүрсний нүүдлүүд
  String? selectionFen;
  List<String> premoveTargets = [];

  // ───── БЛОК: Урьдчилсан нүүдэл (premove) ─────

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

  // ───── БЛОК: Нүд дарах ─────
  // Эхний даралт дүрсийг сонгоно, хоёр дахь нь нүүнэ.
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
        final choice = await choosePromotion(matches);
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

  // ───── БЛОК: Хүү дэвших үед дүрс сонгох цонх ─────
  Future<c.Move?> choosePromotion(List<c.Move> moves) => showDialog<c.Move>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text(Mn.promotion),
      children: [
        for (final m in moves)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, m),
            child: Row(
              children: [
                PieceIcon(colorCode(m.color), m.promotion!.name, size: 36),
                Text(Mn.pieces[m.promotion!.name]!),
              ],
            ),
          ),
      ],
    ),
  );

  // ───── БЛОК: Нүдний дэвсгэр өнгийг сонгох ─────
  // Дарааллаар шалгана: premove → сонгосон → сүүлийн нүүдэл → энгийн.
  Color _squareColor(
    String square, {
    required bool dark,
    required bool chosen,
  }) {
    bool inMove(String? move) =>
        move != null &&
        (move.substring(0, 2) == square || move.substring(2, 4) == square);
    if (inMove(widget.premove)) return dark ? premoveDark : premoveLight;
    if (chosen || widget.hint == square) return selectedColor;
    if (inMove(widget.pos.line.lastOrNull)) {
      return dark ? lastMoveDark : lastMoveLight;
    }
    return dark ? squareDark : squareLight;
  }

  // ───── БЛОК: Очиж болох нүдний тэмдэг ─────
  // Хоосон нүдэнд цэг, дүрстэй нүдэнд цагираг зурна.
  Widget _targetMark({required bool empty}) => Center(
    child: FractionallySizedBox(
      widthFactor: empty ? 0.24 : 0.85,
      heightFactor: empty ? 0.24 : 0.85,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: empty ? dotColor : null,
          border: empty ? null : Border.all(color: ringColor, width: 3),
        ),
      ),
    ),
  );

  // ───── БЛОК: Нэг нүд (өнгө, координат, дүрс, тэмдэг) ─────
  // [x], [y] нь дэлгэц дээрх багана, мөр (зүүн дээд булан 0, 0).
  Widget _square(int x, int y) {
    final file = widget.black ? 7 - x : x;
    final rank = widget.black ? y + 1 : 8 - y;
    final square = String.fromCharCode(97 + file) + rank.toString();
    final piece = widget.pos.game.get(square);
    final dark = (file + rank).isOdd;

    final active = selectionFen == widget.pos.game.fen && widget.onMove != null;
    final premoving = widget.onMove == null && widget.onPremove != null;
    final chosen = (active || premoving) && square == from;
    final target = premoving
        ? premoveTargets.contains(square)
        : active && options.any((m) => m.toAlgebraic == square);
    final coord = TextStyle(
      fontSize: 9,
      fontWeight: FontWeight.w700,
      color: dark ? coordOnDark : coordOnLight,
    );

    return Semantics(
      label: '$square ${piece == null ? '' : Mn.pieces[piece.type.name]}',
      button: true,
      selected: chosen,
      child: GestureDetector(
        key: ValueKey('square-$square'),
        onTap: widget.onMove == null && widget.onPremove == null
            ? null
            : () => tap(square),
        child: ColoredBox(
          color: _squareColor(square, dark: dark, chosen: chosen),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (x == 0)
                Positioned(left: 2, top: 0, child: Text('$rank', style: coord)),
              if (y == 7)
                Positioned(
                  right: 2,
                  bottom: 0,
                  child: Text(square[0], style: coord),
                ),
              if (piece != null)
                Padding(
                  padding: const EdgeInsets.all(3),
                  child: PieceIcon(colorCode(piece.color), piece.type.name),
                ),
              if (target) _targetMark(empty: piece == null),
            ],
          ),
        ),
      ),
    );
  }

  // ───── БЛОК: 8×8 нүдийг угсрах ─────
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Column(
        children: [
          for (var y = 0; y < 8; y++)
            Expanded(
              child: Row(
                children: [
                  for (var x = 0; x < 8; x++) Expanded(child: _square(x, y)),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

// ───── БЛОК: Тоглогчийн мөр (дүрс, нэр, рейтинг, цаг) ─────
// Ж: PlayerStrip(name: 'Бат', detail: 'Цагаан', white: true, active: true)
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
    // ӨНГӨ
    final iconBackground = colors.surfaceContainerHighest;
    final nameColor = colors.onSurface;
    final clockActive = colors.primary; // ээлж нь ирсэн цаг
    final clockActiveText = colors.onPrimary;
    final clockIdle = colors.surfaceContainerHighest; // хүлээж буй цаг
    final clockIdleText = colors.onSurface;

    return Row(
      children: [
        // Зүүн тал: ноёны дүрс
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: iconBackground,
            borderRadius: BorderRadius.circular(8),
          ),
          child: PieceIcon(white ? 'w' : 'b', 'k', size: 29),
        ),
        const SizedBox(width: 10),
        // Дунд: нэр ба тайлбар
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rating == null ? name : '$name ($rating)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.bold, color: nameColor),
              ),
              Text(detail, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        // Баруун тал: цаг (зөвхөн онлайн өрөгт)
        if (clock != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: active ? clockActive : clockIdle,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              clock!,
              style: TextStyle(
                fontFeatures: const [FontFeature.tabularFigures()],
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: active ? clockActiveText : clockIdleText,
              ),
            ),
          ),
      ],
    );
  }
}

// ───── БЛОК: Нүүдлийн түүхийн мөр ─────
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
    // ӨНГӨ
    final background = colors.surfaceContainerLow;
    final moveColor = colors.onSurface;
    final numberColor = colors.onSurface;

    final small = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: numberColor);
    return Container(
      height: 40,
      color: background,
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
                          color: moveColor,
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

// ───── БЛОК: Нэг товчны мэдээлэл (icon, нэр, үйлдэл) ─────
// onTap нь null бол товч бүдэг, идэвхгүй харагдана.
class GameAction {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const GameAction(this.icon, this.label, this.onTap);
}

// ───── БЛОК: Хөлгийн доорх товчнууд ─────
/// Хөлгийн доорх icon бүхий үйлдлийн мөр.
class GameActionBar extends StatelessWidget {
  final List<GameAction> actions;
  const GameActionBar(this.actions, {super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final activeColor = colors.onSurface;
    final disabledColor = colors.onSurface.withValues(alpha: 0.38);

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
                      color: a.onTap == null ? disabledColor : activeColor,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      a.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: a.onTap == null ? disabledColor : activeColor,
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

// ───── БЛОК: Дүнгийн цонх ─────
// Үндсэн товч дарвал true, нөгөөг дарвал false буцаана.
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
  // ӨНГӨ
  const gainColor = Color(0xff2e7d32); // рейтинг нэмэгдсэн
  final lossColor = colors.error; // рейтинг хасагдсан
  final sameColor = colors.onSurface; // өөрчлөгдөөгүй
  final unratedColor = colors.primary; // рейтинггүй өрөг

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
                    ? unratedColor
                    : delta > 0
                    ? gainColor
                    : delta < 0
                    ? lossColor
                    : sameColor,
              ),
            ),
        ],
      ),
      actions: [
        SecondButton(secondary, () => Navigator.pop(ctx, false)),
        MainButton(primary, () => Navigator.pop(ctx, true)),
      ],
    ),
  );
}
