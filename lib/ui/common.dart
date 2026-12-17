// Бүх дэлгэцэд ашиглах гарчиг, товч, контейнер, мөрийн блокууд.
// Өнгө: app_colors.dart. Цэс: app_menu.dart.
import 'package:flutter/material.dart';
import '../mn.dart';
import '../data/cloud.dart';

import 'app_colors.dart';
import 'app_menu.dart';

// ───── БЛОК: Хоосон зай ─────
// Блокуудын хоорондох босоо зай. Бүх дэлгэцэд зэрэг өөрчлөгдөнө.
const gap = SizedBox(height: 16);

// ───── БЛОК: Аппын загвар (өнгө, фонт, товчны хэлбэр) ─────
ThemeData appTheme(
  Brightness brightness, [
  AppColor color = AppColors.initial,
]) {
  final scheme = AppColors.scheme(brightness, color);
  return ThemeData(
    colorScheme: scheme,
    extensions: [AppColors(color)],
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

// ───── БЛОК: Дэлгэцийн хүрээ ─────
/// appBar, body, menu нь тусдаа блок. Жишээ нь AppBar доор, цэс дээр
/// байрлаж болно. body нэг байрлалдаа үлдэх тул хуудасны төлөв хадгалагдана.
class AppPage extends StatelessWidget {
  final AppBar appBar;
  final Widget body;
  final AppMenu? menu;
  final BarPlace? place; // null бол аппын ерөнхий AppBar байрлал.
  final bool gradient; // true бол AppColors.pageGradient дэвсгэртэй.
  const AppPage({
    required this.appBar,
    required this.body,
    this.menu,
    this.place,
    this.gradient = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final barPlace = place ?? AppLayout.appBar;
    final menu = this.menu;
    final menuPlace = menu?.place;
    final title = appBar.title;
    final bottomBar = barPlace == BarPlace.bottom;

    return Scaffold(
      appBar: barPlace == BarPlace.top ? appBar : null,
      body: SafeArea(
        top: barPlace != BarPlace.top,
        left: false,
        right: false,
        bottom: false,
        child: Column(
          children: [
            if (menuPlace == BarPlace.top) menu!,
            Expanded(
              key: const ValueKey('app-page-middle'),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (barPlace == BarPlace.left) SideBar(appBar, onLeft: true),
                  if (menuPlace == BarPlace.left) _sideMenu(menu!, barPlace),
                  Expanded(
                    key: const ValueKey('app-page-content'),
                    child: Builder(
                      builder: (bodyContext) => MediaQuery.removePadding(
                        context: bodyContext,
                        removeTop: true,
                        removeLeft:
                            barPlace == BarPlace.left ||
                            menuPlace == BarPlace.left,
                        removeRight:
                            barPlace == BarPlace.right ||
                            menuPlace == BarPlace.right,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (barPlace.isSide &&
                                title != null &&
                                title is! BrandTitle)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  14,
                                  18,
                                  6,
                                ),
                                child: DefaultTextStyle(
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleLarge!,
                                  child: title,
                                ),
                              ),
                            Expanded(
                              key: const ValueKey('app-page-body'),
                              child: gradient
                                  ? GradientBackground(child: body)
                                  : body,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (menuPlace == BarPlace.right) _sideMenu(menu!, barPlace),
                  if (barPlace == BarPlace.right)
                    SideBar(appBar, onLeft: false),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: bottomBar || menuPlace == BarPlace.bottom
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (bottomBar) ...[
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                  SafeArea(
                    top: false,
                    bottom: menuPlace != BarPlace.bottom,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: SizedBox(
                        height: appBar.preferredSize.height,
                        child: appBar,
                      ),
                    ),
                  ),
                ],
                if (menuPlace == BarPlace.bottom) menu!,
              ],
            )
          : null,
    );
  }

  // AppBar ба цэс нэг талд байвал гаднах AppBar ирмэгийн зайг нэг удаа авна.
  Widget _sideMenu(AppMenu menu, BarPlace barPlace) => Builder(
    builder: (context) => MediaQuery.removePadding(
      context: context,
      removeLeft: barPlace == BarPlace.left,
      removeRight: barPlace == BarPlace.right,
      child: menu,
    ),
  );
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
            child: BlockGroup(children),
          ),
        ),
      ],
    ),
  );
}

// ───── БЛОК: Доторх хэсгүүдийг дарааллаар нь байрлуулах ─────
// Өөр хуудас руу зөөх бүлэгт BlockGroup ашиглана. Гүйлгэх бол гадна нь Body тавина.
class BlockGroup extends StatelessWidget {
  const BlockGroup(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
}

// ───── БЛОК: Gradient дэвсгэр ─────
// Өнгө: app_colors.dart → AppColors.pageGradient.
// Ж: GradientBackground(child: Body([ProfileBlock()]))
class GradientBackground extends StatelessWidget {
  final Widget child;
  const GradientBackground({required this.child, super.key});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(gradient: AppColors.pageGradient(context)),
    child: child,
  );
}

// ───── БЛОК: Агуулгын карт ─────
// Ж: InfoCard([Text('Нэг'), gap, Text('Хоёр')])
class InfoCard extends StatelessWidget {
  final List<Widget> children;
  final VoidCallback? onTap;
  const InfoCard(this.children, {this.onTap, super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: colors.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: BlockGroup(children),
        ),
      ),
    );
  }
}

// ───── БЛОК: Ахицын мөр ─────
// Ж: ProgressRow('Бодлого', 12, 500)
class ProgressRow extends StatelessWidget {
  final String label;
  final int done, total;
  const ProgressRow(this.label, this.done, this.total, {super.key});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Text('$done/$total'),
        ],
      ),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: total == 0 ? 0 : done / total,
        minHeight: 8,
        borderRadius: BorderRadius.circular(8),
        semanticsLabel: label,
      ),
    ],
  );
}

// ───── БЛОК: Том гарчиг ─────
class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {this.color, super.key});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 16),
    child: Text(
      text,
      style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: color),
    ),
  );
}

Widget heading(BuildContext context, String text, {Color? color}) =>
    SectionHeading(text, color: color);

// ───── БЛОК: Алдааны бичвэр ─────
class ErrorText extends StatelessWidget {
  final String text;
  const ErrorText(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(color: Theme.of(context).colorScheme.error));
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
    final cardColor = background ?? AppColors.tileBackground(context);
    final boxColor = iconBackground ?? AppColors.tileIconBackground(context);
    final signColor = iconColor ?? AppColors.tileIcon(context);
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
