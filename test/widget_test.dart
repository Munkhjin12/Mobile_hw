import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shatarplus/main.dart';
import 'package:shatarplus/chess/position.dart';
import 'package:shatarplus/ui/board.dart';
import 'package:shatarplus/mn.dart';

void main() {
  testWidgets('Mobile shell starts an offline game without Supabase', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const ShatarPlus());
    await t.pumpAndSettle();
    expect(find.text(Mn.homeTitle), findsOneWidget);
    await t.tap(find.text(Mn.offline));
    await t.pumpAndSettle();
    await t.tap(find.text(Mn.start));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('square-e2')), findsOneWidget);
    await t.tap(find.text(Mn.resign));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, Mn.resign));
    await t.pumpAndSettle();
    expect(find.text(Mn.lost), findsOneWidget);
  });
  testWidgets('Tap-to-move offers only legal destinations', (t) async {
    final p = Position();
    String? move;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 340,
              child: Board(p, onMove: (m) => move = m),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(String sq) async {
      await t.tap(find.byKey(ValueKey('square-$sq')));
      await t.pump();
    }

    await tap('e2');
    await tap('e5');
    expect(move, isNull);
    await tap('e2');
    await tap('e4');
    expect(move, 'e2e4');
  });
}
