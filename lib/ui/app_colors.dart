// Өнгө солихдоо энэ файлыг засна. ThemeData эндхийн палитраас
// товч, бичвэр, дэвсгэрийн Material өнгийг үүсгэдэг.
import 'package:flutter/material.dart';

/// Кодноос сонгож хэрэглэх бэлэн палитрууд.
enum AppColor {
  green(AppColors.green),
  blue(AppColors.blue),
  purple(AppColors.purple),
  red(AppColors.red),
  brown(AppColors.brown);

  final ({Color strong, Color soft, Color night}) palette;
  const AppColor(this.palette);

  Color get strong => palette.strong;
  Color get soft => palette.soft;
  Color get night => palette.night;
}

class AppColors extends ThemeExtension<AppColors> {
  const AppColors(this.selected);

  // Апп анх асахад хэрэглэх палитр. Жишээ нь AppColor.blue болгож болно.
  static const initial = AppColor.green;

  // Цайвар: ThemeMode.light. Бараан: ThemeMode.dark. Төхөөрөмж дагах: system.
  static const mode = ThemeMode.system;

  // strong: тод өнгө. soft: зөөлөн тодотгол. night: бараан дэвсгэр.
  static const green = (
    strong: Color(0xff254f3a),
    soft: Color(0xffd1e8aa),
    night: Color(0xff141e19),
  );
  static const blue = (
    strong: Color(0xff1f4e79),
    soft: Color(0xffbcdcf5),
    night: Color(0xff121a22),
  );
  static const purple = (
    strong: Color(0xff4a3474),
    soft: Color(0xffdccdf5),
    night: Color(0xff1a1622),
  );
  static const red = (
    strong: Color(0xff7a2e2e),
    soft: Color(0xfff5cfc6),
    night: Color(0xff211615),
  );
  static const brown = (
    strong: Color(0xff5b4030),
    soft: Color(0xffecd3b4),
    night: Color(0xff1d1814),
  );

  // Ерөнхий дэвсгэр, нүүрийн картын бичвэр, рейтинг нэмэгдэх үеийн өнгө.
  static const lightSurface = Color(0xfff7f6ef);
  static const heroText = Color(0xfff7f6ef);
  static const ratingGain = Color(0xff2e7d32);

  // Самбар, сүүлийн нүүдэл, урьдчилсан нүүдэл, сонголт, координат.
  static const squareLight = Color(0xffeae2c7);
  static const squareDark = Color(0xff829973);
  static const lastMoveLight = Color(0xffdce3a5);
  static const lastMoveDark = Color(0xffa8b86e);
  static const premoveLight = Color(0xffe08a7e);
  static const premoveDark = Color(0xffc0645a);
  static const selectedSquare = Color(0xffe8c76e);
  static const coordOnLight = Color(0xff566951);
  static const coordOnDark = Color(0xff24392b);
  static const legalMoveDot = Colors.black26;
  static const captureRing = Colors.black38;

  final AppColor selected;

  /// ThemeData ашиглаагүй дэлгэц, тестэд анхны палитр үйлчилнэ.
  static AppColor selectionOf(BuildContext context) =>
      Theme.of(context).extension<AppColors>()?.selected ?? initial;

  static ColorScheme scheme(Brightness brightness, AppColor color) {
    final dark = brightness == Brightness.dark;
    return ColorScheme.fromSeed(
      seedColor: color.strong,
      brightness: brightness,
    ).copyWith(
      primary: dark ? color.soft : color.strong,
      surface: dark ? color.night : lightSurface,
    );
  }

  // Нийтлэг блокийн өнгийг бүгдэд нь зэрэг өөрчлөх бол энд засна.
  static Color menuBackground(BuildContext context) =>
      Theme.of(context).colorScheme.surfaceContainer;
  static Color menuIndicator(BuildContext context) =>
      Theme.of(context).colorScheme.secondaryContainer;
  static Color tileBackground(BuildContext context) =>
      Theme.of(context).colorScheme.surfaceContainerLow;

  static Color tileIconBackground(BuildContext context) {
    final color = selectionOf(context);
    return Theme.of(context).brightness == Brightness.dark
        ? color.strong
        : color.soft;
  }

  static Color tileIcon(BuildContext context) {
    final color = selectionOf(context);
    return Theme.of(context).brightness == Brightness.dark
        ? color.soft
        : color.strong;
  }

  // ───── Дэлгэцийн намуухан gradient дэвсгэр ─────
  // Нэвтрэх, профайл, найзууд, тохиргоо, бодлого, хичээлийн дэлгэц бүгд эндээс авна.
  // Өнгийг хүчтэй болгох бол tint-ийг нэмнэ. 0 бол нэг өнгийн дэвсгэр болно.
  static Gradient pageGradient(BuildContext context) {
    final color = selectionOf(context);
    final surface = Theme.of(context).colorScheme.surface;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = dark ? 0.55 : 0.50;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      stops: const [0, 0.55, 1],
      colors: [
        Color.lerp(surface, dark ? color.strong : color.soft, tint)!,
        surface,
        Color.lerp(surface, dark ? color.strong : color.soft, tint * 0.6)!,
      ],
    );
  }

  @override
  AppColors copyWith({AppColor? selected}) =>
      AppColors(selected ?? this.selected);

  @override
  AppColors lerp(AppColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}
