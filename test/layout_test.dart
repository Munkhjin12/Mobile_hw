import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shatarplus/main.dart';
import 'package:shatarplus/mn.dart';
import 'package:shatarplus/ui/app_colors.dart';
import 'package:shatarplus/ui/app_menu.dart';
import 'package:shatarplus/ui/app_scope.dart';
import 'package:shatarplus/ui/common.dart';

void main() {
  testWidgets('AppBar and main menu can move independently', (tester) async {
    tester.view.physicalSize = const Size(390, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late StateSetter update;
    var headerPlace = BarPlace.top;
    var menuPlace = BarPlace.bottom;
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return AppPage(
              appBar: AppBar(title: const Text('ShatarPlus')),
              place: headerPlace,
              menu: AppMenu(
                place: menuPlace,
                selectedIndex: selected,
                onSelected: (index) => setState(() => selected = index),
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.home), label: 'Нүүр'),
                  NavigationDestination(
                    icon: Icon(Icons.person),
                    label: 'Профайл',
                  ),
                ],
              ),
              body: const Body([TextField()]),
            );
          },
        ),
      ),
    );

    final field = find.byType(TextField);
    await tester.enterText(field, 'Хадгалсан бичвэр');
    for (final header in BarPlace.values) {
      for (final menu in BarPlace.values) {
        update(() {
          headerPlace = header;
          menuPlace = menu;
        });
        await tester.pumpAndSettle();

        final body = tester.getRect(field);
        final headerRect = tester.getRect(
          header.isSide ? find.byType(SideBar) : find.byType(AppBar),
        );
        final menuRect = tester.getRect(
          menu.isSide
              ? find.byType(NavigationRail)
              : find.byType(NavigationBar),
        );
        expect(
          _onSide(headerRect, body, header),
          isTrue,
          reason: 'AppBar ${header.name}',
        );
        expect(
          _onSide(menuRect, body, menu),
          isTrue,
          reason: 'Menu ${menu.name}',
        );
        expect(find.text('Хадгалсан бичвэр'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }

    await tester.tap(find.text('Профайл'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      1,
    );
  });

  testWidgets('Online block on Play sends a guest to the profile', (
    tester,
  ) async {
    await tester.pumpWidget(const ShatarPlus());
    await tester.pumpAndSettle();

    await tester.tap(find.text(Mn.play));
    await tester.pumpAndSettle();
    final online = find.descendant(
      of: find.byKey(const ValueKey(AppTab.play)),
      matching: find.text(Mn.online),
    );
    await tester.ensureVisible(online);
    await tester.tap(online);
    await tester.pumpAndSettle();

    final menu = tester.widget<AppMenu>(find.byType(AppMenu));
    expect(
      menu.destinations[menu.selectedIndex],
      isA<NavigationDestination>().having(
        (item) => item.label,
        'label',
        Mn.profile,
      ),
    );
    expect(find.text(Mn.offlineConfig), findsOneWidget);
  });

  testWidgets('The AppBar uses code settings without style controls', (
    tester,
  ) async {
    await tester.pumpWidget(const ShatarPlus());
    await tester.pumpAndSettle();

    final material = tester.widget<MaterialApp>(find.byType(MaterialApp));
    final page = tester.widget<AppPage>(find.byType(AppPage));
    final context = tester.element(find.byType(AppPage));
    expect(page.appBar.actions ?? [], isEmpty);
    expect(page.place ?? AppLayout.appBar, AppLayout.appBar);
    expect(AppColors.selectionOf(context), AppColors.initial);
    expect(material.themeMode, AppColors.mode);
  });
}

bool _onSide(Rect block, Rect body, BarPlace place) => switch (place) {
  BarPlace.top => block.bottom <= body.top,
  BarPlace.bottom => block.top >= body.bottom,
  BarPlace.left => block.right <= body.left,
  BarPlace.right => block.left >= body.right,
};
