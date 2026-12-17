import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shatarplus/main.dart';
import 'package:shatarplus/chess/position.dart';
import 'package:shatarplus/chess/offline.dart';
import 'package:shatarplus/ui/app_scope.dart';
import 'package:shatarplus/ui/offline_game.dart';
import 'package:shatarplus/ui/board.dart';
import 'package:shatarplus/ui/local_game.dart';
import 'package:shatarplus/mn.dart';

void main() {
  testWidgets('Guest can play the computer without an account', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const ShatarPlus());
    await t.pumpAndSettle();
    expect(find.text(Mn.homeTitle), findsOneWidget);
    final computer = find
        .descendant(
          of: find.byKey(const ValueKey(AppTab.home)),
          matching: find.text(Mn.offline),
        )
        .first;
    await t.ensureVisible(computer);
    await t.tap(computer);
    await t.pumpAndSettle();
    expect(find.text(Mn.start), findsOneWidget);
  });
  testWidgets('Pass-and-play lets both sides move', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const MaterialApp(home: LocalGameScreen()));
    Future<void> tap(String sq) async {
      await t.tap(find.byKey(ValueKey('square-$sq')));
      await t.pump();
    }

    await tap('e2');
    await tap('e4');
    expect(find.textContaining(Mn.blackToMove), findsOneWidget);
    await tap('e7');
    await tap('e5');
    expect(find.textContaining(Mn.whiteToMove), findsOneWidget);
  });
  testWidgets('The offline board supports play and resignation', (t) async {
    final model = Offline();
    addTearDown(model.dispose);
    await t.pumpWidget(MaterialApp(home: OfflineScreen(model, null)));
    await t.tap(find.text(Mn.start));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('square-e2')), findsOneWidget);
    await t.ensureVisible(find.text(Mn.resign));
    await t.pumpAndSettle();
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

  testWidgets('Premove is queued during the opponent turn', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    String? queued;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Board(
              Position(),
              black: true,
              premoveSide: 'b',
              premove: queued,
              onPremove: (m) => setState(() => queued = m),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const ValueKey('square-e7')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('square-e5')));
    await t.pump();
    expect(queued, 'e7e5');
    await t.tap(find.byKey(const ValueKey('square-a1')));
    await t.pump();
    expect(queued, isNull);
  });
}
