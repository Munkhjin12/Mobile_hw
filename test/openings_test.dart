import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shatarplus/chess/lesson.dart';
import 'package:shatarplus/i18n/openings_mn.dart';
import 'package:shatarplus/ui/openings.dart';
import 'package:shatarplus/mn.dart';

void main() {
  test('All attack and defense lines replay, reverse, and repeat legally', () {
    expect(
      openingLessons
          .where((l) => l.videoSecond != null)
          .map((l) => l.videoSecond),
      [56, 353, 484, 606, 837, 956, 1150, 1263, 1332],
    );
    for (final lesson in openingLessons) {
      for (final defend in [false, true]) {
        final run = LessonRun(lesson, defend: defend),
            initial = run.pos.game.fen;
        expect(
          run.drill.prompts.length,
          (run.drill.moves.split(' ').length + 1) ~/ 2,
        );
        while (!run.done) {
          final before = run.pos.game.fen, move = run.expected;
          expect(run.play('invalid'), false);
          expect(run.pos.game.fen, before);
          expect(run.play(move), true);
          run.undo();
          expect(run.pos.game.fen, before);
          expect(run.play(move), true);
        }
        if (run.drill.moves.endsWith('#')) {
          expect(run.pos.game.in_checkmate, true);
        }
        while (run.index > 0) {
          run.undo();
        }
        run.undo();
        expect(run.pos.game.fen, initial);
      }
    }
  });
  testWidgets('Chapters open, moves advance and undo restores the decision', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const MaterialApp(home: OpeningLibrary()));
    final lesson = find.widgetWithText(LessonTile, openingLessons.first.title);
    await t.ensureVisible(lesson);
    await t.tap(lesson);
    await t.pumpAndSettle();
    // Эхлээд зорилго, эхлэх байрлал харагдана.
    expect(find.text(Mn.lessonGoal), findsOneWidget);
    await t.tap(find.text(Mn.startLesson));
    await t.pumpAndSettle();
    for (final sq in ['c4', 'f7']) {
      final tile = find.byKey(ValueKey('square-$sq'));
      await t.tap(tile);
      await t.pumpAndSettle();
    }
    expect(find.textContaining(Mn.waiting), findsOneWidget);
    await t.pump(const Duration(seconds: 1)); // автомат хариу
    await t.pumpAndSettle();
    expect(find.textContaining('${Mn.opponentReply}: Ke7'), findsOneWidget);
    expect(find.textContaining('2/2'), findsOneWidget);
    await t.ensureVisible(find.text(Mn.undo));
    await t.pumpAndSettle();
    await t.tap(find.text(Mn.undo));
    await t.pumpAndSettle();
    expect(find.textContaining('1/2'), findsOneWidget);
    await t.ensureVisible(find.text(Mn.defend));
    await t.pumpAndSettle();
    await t.tap(find.text(Mn.defend));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text(Mn.startLesson));
    await t.tap(find.text(Mn.startLesson));
    await t.pumpAndSettle();
    expect(find.textContaining('1/1'), findsOneWidget);
  });
}
