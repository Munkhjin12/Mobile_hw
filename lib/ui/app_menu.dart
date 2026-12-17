import 'package:flutter/material.dart';

import 'app_colors.dart';

// ───── КОДООС ЗАСАХ: ЦЭСНИЙ БАЙРЛАЛ ─────
// top = дээр, bottom = доор, left = зүүн, right = баруун.
// Энд нэг утга солиод Hot Restart хийнэ.
abstract final class AppLayout {
  static const appBar = BarPlace.top; // Лого, гарчиг, AppBar-ийн товчнууд.
  static const playerMenu = BarPlace.bottom; // Нүүр, Тоглох, Puzzle, Профайл.
  static const adminMenu = BarPlace.bottom; // Админы үндсэн цэс.
}

/// AppBar болон үндсэн цэс тус тусдаа эдгээр байрлалаас сонгоно.
enum BarPlace {
  top,
  bottom,
  left,
  right;

  bool get isSide => this == left || this == right;
}

/// Нэг цэсийг дөрвөн талд ашиглана. Хажууд босоо, дээр/доор хэвтээ харагдана.
/// Хуудасны дугаар, нээх үйлдэл нь байрлалаас хамаарахгүй.
class AppMenu extends StatelessWidget {
  const AppMenu({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.place = BarPlace.bottom,
    super.key,
  });

  final List<NavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final BarPlace place;

  @override
  Widget build(BuildContext context) {
    if (destinations.length < 2) return const SizedBox.shrink();

    final background = AppColors.menuBackground(context);
    final indicator = AppColors.menuIndicator(context);
    if (place.isSide) {
      return ColoredBox(
        color: background,
        child: SafeArea(
          top: false,
          left: place == BarPlace.left,
          right: place == BarPlace.right,
          child: NavigationRail(
            backgroundColor: background,
            indicatorColor: indicator,
            scrollable: true,
            labelType: NavigationRailLabelType.all,
            selectedIndex: selectedIndex,
            onDestinationSelected: onSelected,
            destinations: [
              for (final item in destinations)
                NavigationRailDestination(
                  icon: Tooltip(message: item.label, child: item.icon),
                  selectedIcon: item.selectedIcon,
                  label: Text(item.label),
                ),
            ],
          ),
        ),
      );
    }

    return MediaQuery.removePadding(
      context: context,
      // Дээд цэсэнд дэлгэцийн доод ирмэгийн зай хэрэггүй.
      removeBottom: place == BarPlace.top,
      child: NavigationBar(
        backgroundColor: background,
        indicatorColor: indicator,
        selectedIndex: selectedIndex,
        onDestinationSelected: onSelected,
        destinations: destinations,
      ),
    );
  }
}
