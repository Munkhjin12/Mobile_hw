import 'package:flutter/material.dart';
import '../mn.dart';
import '../data/cloud.dart';

const forest = Color(0xff254f3a),
    cream = Color(0xfff7f6ef),
    lime = Color(0xffd1e8aa);
const gap = SizedBox(height: 16);
ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: forest, brightness: brightness)
      .copyWith(
        primary: dark ? lime : forest,
        surface: dark ? const Color(0xff141e19) : cream,
      );
  return ThemeData(
    colorScheme: scheme,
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

/// Тоглолтын дэлгэцэд хөлгийг захаас зах хүртэл тавихын тулд flush: true.
/// Бусад элементийг [inset]-ээр ороож хажуугийн зайтай болгоно.
Widget inset(Widget child) =>
    Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: child);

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

Widget heading(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(top: 6, bottom: 16),
  child: Text(text, style: Theme.of(context).textTheme.headlineMedium),
);

class ActionTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;
  const ActionTile(
    this.icon,
    this.title,
    this.subtitle,
    this.onTap, {
    super.key,
  });
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    elevation: 0,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? forest
              : lime,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          size: 22,
          color: Theme.of(context).brightness == Brightness.dark
              ? lime
              : forest,
        ),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

Future<T?> push<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));
Future<bool> confirm(BuildContext context, String title, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(Mn.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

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

  Widget get feedback => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (busy) const LinearProgressIndicator(),
      if (error != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
    ],
  );
}
