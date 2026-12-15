// ╔══════════════════════════════════════════════════════════════════╗
// ║ common.dart — бүх дэлгэцэд ашигладаг өнгө ба бэлэн эд ангиуд     ║
// ║                                                                  ║
// ║ БҮХ АППЫН өнгийг солих бол доорх "ЕРӨНХИЙ ӨНГӨ" блокийг өөрчил.  ║
// ║ ГАНЦ ХЭСГИЙН өнгийг солих бол тухайн блок доторх "ӨНГӨ" мөрийг   ║
// ║ өөрчил. Өнгийг Color(0xffRRGGBB) гэж бичнэ, ж: Color(0xffd32f2f) ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/material.dart';
import '../mn.dart';
import '../data/cloud.dart';

// ───── БЛОК: ЕРӨНХИЙ ӨНГӨ (бэлэн өнгөнөөс сонгоно) ─────
// Апп асахад гарах өнгийг доорх нэг үгээр солино:
//   AppColor.green, AppColor.blue, AppColor.purple, AppColor.red, AppColor.brown
const appColor = AppColor.green;

// Шинэ өнгө нэмэх бол жагсаалтад нэг мөр нэмнэ. Апп доторх палитрын цэсэнд
// өөрөө гарч ирнэ. Дараалал: нэр, бараан өнгө, цайвар өнгө, бараан дэвсгэр.
enum AppColor {
  green('Ногоон', Color(0xff254f3a), Color(0xffd1e8aa), Color(0xff141e19)),
  blue('Цэнхэр', Color(0xff1f4e79), Color(0xffbcdcf5), Color(0xff121a22)),
  purple('Нил ягаан', Color(0xff4a3474), Color(0xffdccdf5), Color(0xff1a1622)),
  red('Улаан', Color(0xff7a2e2e), Color(0xfff5cfc6), Color(0xff211615)),
  brown('Бор', Color(0xff5b4030), Color(0xffecd3b4), Color(0xff1d1814));

  final String label;
  final Color strong; // бараан өнгө: товч, карт
  final Color soft; // цайвар өнгө: тодотгол, icon-ы дэвсгэр
  final Color night; // бараан горимын дэвсгэр
  const AppColor(this.label, this.strong, this.soft, this.night);

  /// Одоо сонгогдсон өнгө. Ж: AppColor.of(context).strong
  static AppColor of(BuildContext context) =>
      Theme.of(context).extension<_Picked>()?.color ?? appColor;
}

const cream = Color(0xfff7f6ef); // цайвар горимын дэвсгэр, бүх өнгөнд нийтлэг

// Сонгосон өнгө, мөрийн байрлалыг аппын загварт (Theme) хадгална.
// Ингэснээр бүх дэлгэц эдгээрийг шууд мэднэ.
class _Picked extends ThemeExtension<_Picked> {
  final AppColor color;
  final BarPlace place;
  const _Picked(this.color, this.place);
  @override
  _Picked copyWith() => this;
  @override
  _Picked lerp(_Picked? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

/// Цайвар, бараан горимд өөр өнгө өгөх. Ж: tone(context, Colors.white, Colors.black)
Color tone(BuildContext context, Color light, Color dark) =>
    Theme.of(context).brightness == Brightness.dark ? dark : light;

// ───── БЛОК: МӨРИЙН БАЙРЛАЛ (лого, гарчиг, буцах сум) ─────
// Апп асахад мөр хаана гарахыг доорх нэг үгээр солино:
//   BarPlace.top, BarPlace.bottom, BarPlace.left, BarPlace.right
const barPlace = BarPlace.top;

enum BarPlace {
  top('Дээр', Icons.border_top),
  bottom('Доор', Icons.border_bottom),
  left('Зүүн', Icons.border_left),
  right('Баруун', Icons.border_right);

  final String label;
  final IconData icon;
  const BarPlace(this.label, this.icon);

  /// Одоо сонгогдсон байрлал.
  static BarPlace of(BuildContext context) =>
      Theme.of(context).extension<_Picked>()?.place ?? barPlace;
}

// ───── БЛОК: Хоосон зай ─────
// Блокуудын хоорондох босоо зай. Бүх дэлгэцэд зэрэг өөрчлөгдөнө.
const gap = SizedBox(height: 16);

// ───── БЛОК: Аппын загвар (өнгө, фонт, товчны хэлбэр) ─────
ThemeData appTheme(
  Brightness brightness, [
  AppColor color = appColor,
  BarPlace place = barPlace,
]) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: color.strong,
        brightness: brightness,
      ).copyWith(
        primary: dark ? color.soft : color.strong,
        surface: dark ? color.night : cream,
      );
  return ThemeData(
    colorScheme: scheme,
    extensions: [_Picked(color, place)],
    scaffoldBackgroundColor: scheme.surface,
    useMaterial3: true,
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textTheme: TextTheme(
      headlineMedium: TextStyle(
        fontFamily: 'Noto Serif',
        fontWeight: FontWeight.bold,
        color: scheme.onSurface,
      ),
    ),
  );
}

// ───── БЛОК: Хажуугийн зай ─────
/// Тоглолтын дэлгэцэд хөлгийг захаас зах хүртэл тавихын тулд flush: true.
/// Бусад элементийг [inset]-ээр ороож хажуугийн зайтай болгоно.
Widget inset(Widget child) =>
    Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: child);

// ───── БЛОК: Дэлгэцийн хүрээ (мөр + бие + доод цэс) ─────
/// Мөр нь сонгосон байрлалд ([BarPlace]) гарна.
/// Ганц дэлгэцэд өөрөөр тавих бол: AppPage(place: BarPlace.left, ...)
class AppPage extends StatelessWidget {
  final AppBar appBar;
  final Widget body;
  final Widget? bottomNav;
  final BarPlace? place; // null бол нийтлэг байрлал
  const AppPage({
    required this.appBar,
    required this.body,
    this.bottomNav,
    this.place,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final place = this.place ?? BarPlace.of(context);
    final left = place == BarPlace.left, right = place == BarPlace.right;
    final title = appBar.title;

    return Scaffold(
      appBar: place == BarPlace.top ? appBar : null,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (left) SideBar(appBar, onLeft: true),
          // key нь мөрийн байрлал солигдоход хуудасны төлвийг хадгална.
          Expanded(
            key: const ValueKey('page'),
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: left,
              removeRight: right,
              child: SafeArea(
                top: place != BarPlace.top,
                left: false,
                right: false,
                bottom: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Хажуугийн мөрөнд гарчиг багтахгүй тул энд хэвтээ бичнэ.
                    if ((left || right) &&
                        title != null &&
                        title is! BrandTitle)
                      _pageTitle(context, title),
                    Expanded(key: const ValueKey('body'), child: body),
                  ],
                ),
              ),
            ),
          ),
          if (right) SideBar(appBar, onLeft: false),
        ],
      ),
      bottomNavigationBar: place == BarPlace.bottom
          ? _bottomBar(context)
          : bottomNav,
    );
  }

  // ───── БЛОК: Хажуугийн мөртэй үеийн гарчиг ─────
  Widget _pageTitle(BuildContext context, Widget title) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
    child: DefaultTextStyle(
      style: Theme.of(context).textTheme.titleLarge!,
      child: title,
    ),
  );

  // ───── БЛОК: Доод талын мөр (зураас + мөр + доод цэс) ─────
  Widget _bottomBar(BuildContext context) {
    // ӨНГӨ
    final lineColor = Theme.of(context).colorScheme.outlineVariant;

    // Утасны дээд ирмэгийн зай (цаг, батарей) энд хэрэггүй тул хасна.
    final bar = MediaQuery.removePadding(
      context: context,
      removeTop: true,
      child: SizedBox(height: appBar.preferredSize.height, child: appBar),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(height: 1, thickness: 1, color: lineColor),
        // Доод цэсгүй бол утасны доод ирмэгээс зай авна.
        if (bottomNav == null) SafeArea(top: false, child: bar) else bar,
        ?bottomNav,
      ],
    );
  }
}

// ───── БЛОК: Хажуугийн босоо мөр ─────
/// [appBar]-ын товчнуудыг дээрээс доош байрлуулна: буцах сум эсвэл лого,
/// доод талд нь бусад товч.
class SideBar extends StatelessWidget {
  final AppBar appBar;
  final bool onLeft; // зүүн талд байгаа эсэх
  const SideBar(this.appBar, {required this.onLeft, super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final background = appBar.backgroundColor ?? colors.surface;
    final lineColor = colors.outlineVariant;

    final line = BorderSide(color: lineColor);
    final canGoBack = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Material(
      color: background,
      shape: Border(
        left: onLeft ? BorderSide.none : line,
        right: onLeft ? line : BorderSide.none,
      ),
      child: SafeArea(
        left: onLeft,
        right: !onLeft,
        child: SizedBox(
          width: 56, // мөрийн өргөн
          child: Column(
            children: [
              const SizedBox(height: 8),
              if (canGoBack) const BackButton(),
              if (appBar.title is BrandTitle) const BrandLogo(),
              const Spacer(),
              ...?appBar.actions,
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

// ───── БЛОК: Хуудасны бие ─────
/// Блокуудыг дээрээс доош дарааллаар нь байрлуулж, гүйлгэдэг болгоно.
class Body extends StatelessWidget {
  final List<Widget> children;
  final bool flush;
  const Body(this.children, {this.flush = false, super.key});
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ListView(
      padding: flush
          ? const EdgeInsets.fromLTRB(0, 8, 0, 26)
          : const EdgeInsets.fromLTRB(18, 12, 18, 26),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    ),
  );
}

// ───── БЛОК: Том гарчиг ─────
/// Ж: heading(context, 'Гарчиг', color: Colors.red)
Widget heading(BuildContext context, String text, {Color? color}) => Padding(
  padding: const EdgeInsets.only(top: 6, bottom: 16),
  child: Text(
    text,
    style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: color),
  ),
);

// ───── БЛОК: Улаан анхааруулга текст ─────
class ErrorText extends StatelessWidget {
  final String text;
  const ErrorText(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final textColor = Theme.of(context).colorScheme.error;

    return Text(text, style: TextStyle(color: textColor));
  }
}

// ───── БЛОК: Үндсэн товч (дүүрэн өнгөтэй) ─────
/// Ж: MainButton('Эхлэх', start, color: Colors.blue, textColor: Colors.white)
class MainButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed; // null бол товч идэвхгүй
  final IconData? icon;
  final Color? color, textColor;
  const MainButton(
    this.label,
    this.onPressed, {
    this.icon,
    this.color,
    this.textColor,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final background = color ?? colors.primary;
    final foreground = textColor ?? colors.onPrimary;

    final style = FilledButton.styleFrom(
      backgroundColor: background,
      foregroundColor: foreground,
    );
    if (icon == null) {
      return FilledButton(
        style: style,
        onPressed: onPressed,
        child: Text(label),
      );
    }
    return FilledButton.icon(
      style: style,
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

// ───── БЛОК: Хүрээтэй товч ─────
class SecondButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  const SecondButton(
    this.label,
    this.onPressed, {
    this.icon,
    this.color,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final textColor = color ?? Theme.of(context).colorScheme.primary;

    final style = OutlinedButton.styleFrom(foregroundColor: textColor);
    if (icon == null) {
      return OutlinedButton(
        style: style,
        onPressed: onPressed,
        child: Text(label),
      );
    }
    return OutlinedButton.icon(
      style: style,
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

// ───── БЛОК: Текстэн товч (дэвсгэргүй) ─────
class LinkButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  const LinkButton(
    this.label,
    this.onPressed, {
    this.icon,
    this.color,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final textColor = color ?? Theme.of(context).colorScheme.primary;

    final style = TextButton.styleFrom(foregroundColor: textColor);
    if (icon == null) {
      return TextButton(style: style, onPressed: onPressed, child: Text(label));
    }
    return TextButton.icon(
      style: style,
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

// ───── БЛОК: Сонголтын мөр (нэгийг нь сонгоно) ─────
/// Ж: ChoiceBar({1: 'Нэг', 2: 'Хоёр'}, value, (v) => setState(() => value = v))
class ChoiceBar<T> extends StatelessWidget {
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T>? onChanged;
  const ChoiceBar(this.options, this.selected, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final selectedColor = colors.secondaryContainer;
    final selectedText = colors.onSecondaryContainer;

    return SegmentedButton<T>(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: selectedColor,
        selectedForegroundColor: selectedText,
      ),
      segments: [
        for (final o in options.entries)
          ButtonSegment(value: o.key, label: Text(o.value)),
      ],
      selected: {selected},
      onSelectionChanged: onChanged == null ? null : (v) => onChanged!(v.first),
    );
  }
}

// ───── БЛОК: Дардаг мөр (icon, гарчиг, тайлбар, сум) ─────
/// Өнгийг нь өгөөгүй бол доорх "ӨНГӨ" хэсгийн өнгийг хэрэглэнэ.
class ActionTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;
  final Color? background, iconBackground, iconColor, textColor;
  const ActionTile(
    this.icon,
    this.title,
    this.subtitle,
    this.onTap, {
    this.background,
    this.iconBackground,
    this.iconColor,
    this.textColor,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final picked = AppColor.of(context); // сонгосон өнгө
    final cardColor = background ?? colors.surfaceContainerLow;
    final boxColor =
        iconBackground ?? tone(context, picked.soft, picked.strong);
    final signColor = iconColor ?? tone(context, picked.strong, picked.soft);
    final titleColor = textColor ?? colors.onSurface;
    final subtitleColor = textColor ?? colors.onSurfaceVariant;

    return Card(
      color: cardColor,
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: boxColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 22, color: signColor),
        ),
        title: Text(
          title,
          style: TextStyle(fontWeight: FontWeight.bold, color: titleColor),
        ),
        subtitle: Text(subtitle, style: TextStyle(color: subtitleColor)),
        trailing: Icon(Icons.chevron_right, color: subtitleColor),
        onTap: onTap,
      ),
    );
  }
}

// ───── БЛОК: Лого ─────
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: Image.asset('assets/icon.png', width: 32, height: 32),
  );
}

// ───── БЛОК: Лого ба нэр (дээд, доод мөрөнд) ─────
class BrandTitle extends StatelessWidget {
  final String text;
  final double? letterSpacing;
  const BrandTitle(this.text, {this.letterSpacing, super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final textColor = Theme.of(context).colorScheme.onSurface;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const BrandLogo(),
        const SizedBox(width: 9),
        // Нарийн дэлгэцэд багтахгүй бол төгсгөлийг нь "…" болгоно.
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w800,
              letterSpacing: letterSpacing,
            ),
          ),
        ),
      ],
    );
  }
}

// ───── БЛОК: Аппын өнгө сонгох товч (палитр) ─────
// Ж: ColorButton(color, (c) => setState(() => color = c))
class ColorButton extends StatelessWidget {
  final AppColor selected;
  final ValueChanged<AppColor> onSelected;
  const ColorButton(this.selected, this.onSelected, {super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final iconColor = Theme.of(context).colorScheme.onSurfaceVariant;

    return PopupMenuButton<AppColor>(
      tooltip: Mn.pickColor,
      icon: Icon(Icons.palette_outlined, color: iconColor),
      initialValue: selected,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final c in AppColor.values)
          PopupMenuItem(
            value: c,
            child: Row(
              children: [
                CircleAvatar(radius: 11, backgroundColor: c.strong),
                const SizedBox(width: 12),
                Expanded(child: Text(c.label)),
                if (c == selected) const Icon(Icons.check, size: 20),
              ],
            ),
          ),
      ],
    );
  }
}

// ───── БЛОК: Мөрийн байрлал сонгох товч ─────
// Ж: PlaceButton(place, (p) => setState(() => place = p))
class PlaceButton extends StatelessWidget {
  final BarPlace selected;
  final ValueChanged<BarPlace> onSelected;
  const PlaceButton(this.selected, this.onSelected, {super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final iconColor = Theme.of(context).colorScheme.onSurfaceVariant;

    return PopupMenuButton<BarPlace>(
      tooltip: Mn.pickPlace,
      icon: Icon(selected.icon, color: iconColor),
      initialValue: selected,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final p in BarPlace.values)
          PopupMenuItem(
            value: p,
            child: Row(
              children: [
                Icon(p.icon, size: 22),
                const SizedBox(width: 12),
                Expanded(child: Text(p.label)),
                if (p == selected) const Icon(Icons.check, size: 20),
              ],
            ),
          ),
      ],
    );
  }
}

// ───── БЛОК: Цайвар, бараан горим солих товч ─────
class ThemeButton extends StatelessWidget {
  final VoidCallback onPressed;
  const ThemeButton(this.onPressed, {super.key});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // ӨНГӨ
    final iconColor = Theme.of(context).colorScheme.onSurfaceVariant;

    return IconButton(
      tooltip: Mn.theme,
      color: iconColor,
      onPressed: onPressed,
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
    );
  }
}

// ───── БЛОК: Шинэ дэлгэц нээх ─────
Future<T?> push<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));

// ───── БЛОК: "Итгэлтэй байна уу?" цонх ─────
/// Зөвшөөрвөл true, болиулбал false буцаана.
Future<bool> confirm(BuildContext context, String title, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        actions: [
          LinkButton(Mn.cancel, () => Navigator.pop(ctx, false)),
          MainButton(action, () => Navigator.pop(ctx, true)),
        ],
      ),
    ) ??
    false;

// ───── БЛОК: Сервертэй ажилладаг дэлгэцийн суурь ─────
/// [run] нь ажил хийх зуур busy = true болгож, алдаа гарвал error-т
/// монгол тайлбарыг хадгална. [feedback] нь энэ хоёрыг дэлгэцэд харуулна.
abstract class TaskState<T extends StatefulWidget> extends State<T> {
  bool busy = false;
  String? error;
  Future<void> run(Future<void> Function() fn) async {
    if (busy || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await fn();
    } catch (e) {
      if (mounted) setState(() => error = message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // ───── БЛОК: Ачаалж буй зураас ба алдааны текст ─────
  Widget get feedback => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (busy) const LinearProgressIndicator(),
      if (error != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: ErrorText(error!),
        ),
    ],
  );
}
