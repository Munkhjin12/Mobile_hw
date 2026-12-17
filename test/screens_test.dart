// Бүх дэлгэцийг утасны нарийн, вебийн өргөн хэмжээ, цайвар ба бараан горимд
// зурж, хэтрэлт болон алдаа байхгүйг шалгана. Сүлжээ хэрэггүй.
// Зургийг нь үзэх бол: SHOTS=/замын/хавтас flutter test test/screens_test.dart
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shatarplus/data/device_store.dart';
import 'package:shatarplus/i18n/openings_mn.dart';
import 'package:shatarplus/main.dart';
import 'package:shatarplus/mn.dart';
import 'package:shatarplus/ui/app_scope.dart';
import 'package:shatarplus/ui/board.dart';
import 'package:shatarplus/ui/common.dart';
import 'package:shatarplus/ui/online.dart';
import 'package:shatarplus/ui/openings.dart';
import 'package:shatarplus/ui/password_recovery.dart';
import 'package:shatarplus/ui/practice.dart';
import 'package:shatarplus/ui/puzzles.dart';
import 'support/fake_cloud.dart';

final shots = Platform.environment['SHOTS'];

void main() {
  setUpAll(() async {
    if (shots == null) return;
    autoUpdateGoldenFiles = true;
    Future<void> font(String name, String path) =>
        (FontLoader(name)..addFont(
              Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
            ))
            .load();
    for (final name in ['Roboto', 'Noto Serif']) {
      await font(name, 'assets/fonts/NotoSerif-Bold.ttf');
    }
    final flutter = File(Platform.resolvedExecutable).parent.path;
    final icons = File(
      '${flutter.split('/bin/cache').first}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) await font('MaterialIcons', icons.path);
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await deviceStore.load();
  });

  for (final (view, size) in [
    ('phone', const Size(360, 740)),
    ('wide', const Size(1200, 800)),
  ]) {
    for (final mode in Brightness.values) {
      final name = '${view}_${mode.name}';

      Future<void> start(WidgetTester t, Widget app) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.platformBrightnessTestValue = mode;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearAllTestValues);
        await t.pumpWidget(app);
        await t.pumpAndSettle();
      }

      Future<void> check(WidgetTester t, String screen) async {
        expect(t.takeException(), isNull, reason: '$screen $name');
        if (shots == null) return;
        await t.runAsync(() async {
          for (final e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await t.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('$shots/${screen}_$name.png'),
        );
      }

      testWidgets('Guest screens · $name', (t) async {
        final cloud = FakeCloud();
        await start(t, ShatarPlus(db: cloud.db));
        await check(t, 'guest_home');
        await _tab(t, Mn.play);
        await check(t, 'guest_play');
        await _tab(t, Mn.puzzle);
        await check(t, 'guest_puzzle');
        await _tab(t, Mn.profile);
        await check(t, 'login_player');
        await _tap(t, find.text(Mn.noAccount));
        expect(find.text(Mn.username), findsOneWidget);
        await check(t, 'signup');
        await _tap(t, find.text(Mn.adminRole));
        expect(find.text(Mn.adminLogin), findsOneWidget);
        await check(t, 'login_admin');
        await _tap(t, find.text(Mn.settings));
        await check(t, 'guest_settings');
      });

      testWidgets('Games on one device · $name', (t) async {
        await start(t, const ShatarPlus());
        final home = find.byKey(const ValueKey(AppTab.home));
        Finder tile(String s) =>
            find.descendant(of: home, matching: find.text(s));
        await _tap(t, tile(Mn.offline));
        await check(t, 'computer_setup');
        await _tap(t, find.text(Mn.start));
        await check(t, 'computer_game');
        await _tap(t, find.byType(BackButton));
        await _tap(t, tile(Mn.passPlay));
        await check(t, 'local_game');
      });

      testWidgets('Lessons · $name', (t) async {
        await start(
          t,
          MaterialApp(
            theme: appTheme(Brightness.light),
            darkTheme: appTheme(Brightness.dark),
            home: const OpeningLibrary(),
          ),
        );
        await check(t, 'lessons');
        await _tap(t, find.text(Mn.startLesson));
        await check(t, 'lesson_goal');
        await _tap(t, find.text(Mn.startLesson));
        await _move(t, 'c4', 'f7');
        await t.pump(const Duration(seconds: 1));
        await t.pumpAndSettle();
        await check(t, 'lesson_reply');
        await _move(t, 'c3', 'd5');
        expect(find.text(Mn.lessonDone), findsOneWidget);
        await check(t, 'lesson_done');
        await _tap(t, find.byType(BackButton));
        expect(find.textContaining('1/2'), findsOneWidget);
      });

      testWidgets('Puzzles · $name', (t) async {
        final cloud = FakeCloud();
        await cloud.signIn();
        await start(t, ShatarPlus(db: cloud.db));
        await _tab(t, Mn.puzzle);
        expect(find.text('23/105'), findsOneWidget);
        await check(t, 'puzzle_path');
        // Түгжээтэй дугаар нээгдэхгүй.
        await _tap(
          t,
          find.byWidgetPredicate((w) => w is PuzzleNumber && w.number == 25),
        );
        expect(find.text(Mn.puzzleLocked), findsOneWidget);
        expect(cloud.calls, isNot(contains('open_puzzle')));
        await _tap(t, find.textContaining('${Mn.nextPuzzle} · №24'));
        await check(t, 'puzzle_solve');
        await _tap(t, find.text(Mn.hint));
        expect(find.textContaining('b1'), findsWidgets);
        await _move(t, 'b1', 'b7');
        expect(find.text(Mn.failed), findsOneWidget);
        await check(t, 'puzzle_failed');
        await _tap(t, find.text(Mn.retry));
        await _move(t, 'b1', 'a1');
        expect(find.text(Mn.solved), findsOneWidget);
        await check(t, 'puzzle_solved');
        cloud
          ..solved = 24
          ..remaining = 0
          ..allowed = false;
        await _tap(t, find.text(Mn.nextPuzzle));
        expect(find.text(Mn.limitReached), findsOneWidget);
        await check(t, 'puzzle_limit');
        await _tap(t, find.byType(BackButton));
        expect(find.text('24/105'), findsOneWidget);
      });

      testWidgets('Profile, friends, premium · $name', (t) async {
        final cloud = FakeCloud()
          ..friends = [
            fakePlayer('Номин-Эрдэнэ', 'ABCD2345', 'friend'),
            fakePlayer('Бат', 'BCDE2345', 'incoming'),
            fakePlayer('Болормаа', 'CDEF2345', 'outgoing'),
          ]
          ..games = [
            fakeGame(1),
            fakeGame(2, winner: 'b', delta: -16),
            fakeGame(3, winner: null, delta: 0),
          ];
        await cloud.signIn();
        await start(t, ShatarPlus(db: cloud.db));
        await check(t, 'home');
        await _tab(t, Mn.profile);
        expect(find.textContaining('K7M2 QX9P'), findsOneWidget);
        expect(find.textContaining('example.test'), findsNothing);
        await check(t, 'profile');
        await t.ensureVisible(find.text(Mn.allGames));
        await t.pumpAndSettle();
        await check(t, 'profile_history');
        await _tap(t, find.text(Mn.allGames));
        await check(t, 'history');
        await _tap(t, find.byType(BackButton));
        await _tap(t, find.text(Mn.settings));
        expect(find.textContaining('saruul@example.test'), findsOneWidget);
        await check(t, 'settings');
        await _tap(t, find.byType(BackButton));
        await _tap(t, find.text(Mn.premium));
        await check(t, 'premium');
        await _tap(t, find.byType(BackButton));
        await _tap(t, find.text(Mn.friends).last);
        await check(t, 'friends');
        await _tap(t, find.text('Номин-Эрдэнэ'));
        expect(find.textContaining('ABCD 2345'), findsOneWidget);
        await check(t, 'friend_profile');
        await _tap(t, find.text(Mn.playFriendOnline));
        await check(t, 'challenge');
      });

      testWidgets('Empty, premium, loading and error · $name', (t) async {
        final cloud = FakeCloud(premium: true)..hold = Completer<void>();
        await cloud.signIn();
        await start(t, const SizedBox());
        await t.pumpWidget(ShatarPlus(db: cloud.db));
        await t.pump();
        await t.tap(find.text(Mn.profile));
        await t.pump(const Duration(milliseconds: 300));
        expect(find.byType(LinearProgressIndicator), findsWidgets);
        expect(t.takeException(), isNull);
        cloud.hold!.complete();
        cloud.hold = null;
        await t.pumpAndSettle();
        expect(find.text(Mn.paidActive), findsOneWidget);
        expect(find.text(Mn.noGames), findsOneWidget);
        await check(t, 'profile_premium');
        await _tab(t, Mn.puzzle);
        expect(find.textContaining(Mn.unlimited), findsOneWidget);
        cloud.offline = true;
        await _tab(t, Mn.profile);
        expect(find.text(Mn.retry), findsOneWidget);
        await check(t, 'profile_error');
        cloud.offline = false;
        await _tap(t, find.text(Mn.retry));
        expect(find.text(Mn.retry), findsNothing);
        await _tap(t, find.text(Mn.friends).last);
        expect(find.text(Mn.noFriends), findsOneWidget);
        await check(t, 'friends_empty');
      });

      testWidgets('Online lobby, recovery, analysis · $name', (t) async {
        final cloud = FakeCloud()..games = [fakeGame(1)];
        await cloud.signIn();
        Widget app(Widget home) => MaterialApp(
          theme: appTheme(Brightness.light),
          darkTheme: appTheme(Brightness.dark),
          home: home,
        );
        await start(t, app(Lobby(cloud.db)));
        expect(find.textContaining('Тэмүүлэн'), findsOneWidget);
        await check(t, 'lobby');
        await t.pumpWidget(
          app(
            PasswordRecovery(cloud.db, Uri.parse('http://fake.test/recover')),
          ),
        );
        await t.pumpAndSettle();
        await check(t, 'recovery');
        await t.pumpWidget(
          app(
            const Scaffold(
              body: Body([
                ScoreChart([0, 40, -120, 300]),
                MoveGrade({
                  'ply': 1,
                  'san': 'e4',
                  'best': 'd4',
                  'grade': 'good',
                }),
              ]),
            ),
          ),
        );
        await t.pumpAndSettle();
        await check(t, 'analysis_blocks');
      });

      testWidgets('Admin · $name', (t) async {
        final cloud = FakeCloud(admin: true);
        await cloud.signIn();
        await start(t, ShatarPlus(db: cloud.db));
        await check(t, 'admin_dashboard');
        await _tab(t, Mn.requests);
        await check(t, 'admin_requests');
        await _tab(t, Mn.users);
        await check(t, 'admin_users');
        await _tab(t, Mn.addPuzzleShort);
        await check(t, 'editor_position');
        for (final (from, to) in [('f2', 'f3'), ('e7', 'e5')]) {
          await _move(t, from, to);
        }
        await _tap(t, find.text(Mn.createFromPosition));
        expect(find.textContaining(Mn.setupMove), findsOneWidget);
        await _move(t, 'g2', 'g4');
        expect(find.textContaining(Mn.solverMove), findsWidgets);
        await check(t, 'editor_solution');
        await _move(t, 'd8', 'h4');
        await _tap(t, find.text(Mn.preview));
        await _tap(t, find.text(Mn.next));
        await check(t, 'editor_preview');
        await t.enterText(find.widgetWithText(TextField, Mn.rating), '50');
        await _tap(t, find.text(Mn.savePuzzle));
        expect(find.text(Mn.ratingRule), findsOneWidget);
        await t.enterText(find.widgetWithText(TextField, Mn.rating), '600');
        await t.enterText(find.widgetWithText(TextField, Mn.themes), 'мад, f3');
        // functions.invoke биеэ тусдаа isolate дээр кодчилдог тул бодит цагаар
        // хүлээнэ.
        await t.ensureVisible(find.text(Mn.savePuzzle));
        await t.pumpAndSettle();
        await t.tap(find.text(Mn.savePuzzle));
        for (var i = 0; i < 50 && !cloud.calls.last.startsWith('add'); i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await t.pump();
        }
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await t.pumpAndSettle();
        expect(find.textContaining('№106'), findsOneWidget);
        final sent = cloud.calls.last;
        expect(sent, contains('"line":["g2g4","d8h4"]'));
        expect(sent, contains('"rating":600'));
        expect(sent, contains('"themes":["мад","f3"]'));
        await check(t, 'editor_saved');
      });
    }
  }

  testWidgets('Friend search, request and answers use real state', (t) async {
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final cloud = FakeCloud()
      ..players = [fakePlayer('Тэмүүлэн', 'DEFG2345')]
      ..friends = [fakePlayer('Бат', 'BCDE2345', 'incoming')];
    await cloud.signIn();
    await t.pumpWidget(ShatarPlus(db: cloud.db));
    await t.pumpAndSettle();
    await _tap(
      t,
      find.descendant(
        of: find.byKey(const ValueKey(AppTab.home)),
        matching: find.text(Mn.friends),
      ),
    );
    await _tap(t, find.text(Mn.accept));
    expect(find.text('${Mn.friends} (1)'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'DEFG');
    await _tap(t, find.widgetWithText(FilledButton, Mn.search));
    expect(cloud.calls, isNot(contains('find_players')));
    await _tap(t, find.text(Mn.byName));
    await t.enterText(find.byType(TextField), 'тэмүү');
    await _tap(t, find.widgetWithText(FilledButton, Mn.search));
    await _tap(t, find.text(Mn.sendRequest));
    expect(find.text(Mn.pendingRequest), findsWidgets);
    await _tap(t, find.text(Mn.cancelRequest).first);
    expect(find.text(Mn.sendRequest), findsOneWidget);
  });

  testWidgets('Invite a friend with a chosen time and handle every answer', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final cloud = FakeCloud()
      ..friends = [fakePlayer('Номин', 'ABCD2345', 'friend')];
    await cloud.signIn();
    await t.pumpWidget(ShatarPlus(db: cloud.db));
    await t.pumpAndSettle();
    // Хүлээх дэлгэцийн зураас зогсолтгүй хөдөлдөг тул pumpAndSettle хэрэглэхгүй.
    Future<void> wait([int seconds = 1]) async {
      await t.pump(Duration(seconds: seconds));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
    }

    await _tap(
      t,
      find.descendant(
        of: find.byKey(const ValueKey(AppTab.home)),
        matching: find.text(Mn.friends),
      ),
    );
    await _tap(t, find.text(Mn.playFriendOnline));
    await _tap(t, find.text(Mn.minuteCount(15)));
    await t.tap(find.text(Mn.invite));
    await wait();
    expect(cloud.lastMinutes, 15);
    expect(find.text(Mn.inviteWaiting), findsOneWidget);

    cloud.challenge = {'status': 'counter', 'minutes': 5};
    await wait(3);
    expect(find.textContaining(Mn.counterOffer), findsOneWidget);
    cloud.challenge = {'status': 'gone'};
    await wait(3);
    expect(find.text(Mn.inviteClosed), findsOneWidget);

    // Дэлгэцээс гарвал урилга цуцлагдана.
    cloud.challenge = {'status': 'waiting'};
    await t.tap(find.text(Mn.invite));
    await wait();
    final before = cloud.calls.where((c) => c == 'challenge_close').length;
    await t.tap(find.byType(BackButton));
    await wait();
    expect(cloud.calls.where((c) => c == 'challenge_close').length, before + 1);

    // Ирсэн урилга бусад дэлгэцийн дээр гарна.
    cloud.invites = [
      {...fakePlayer('Номин', 'ABCD2345'), 'minutes': 3},
    ];
    await wait(5);
    expect(find.text(Mn.invited('Номин', 3)), findsOneWidget);
    await t.tap(find.text(Mn.otherTime));
    await wait();
    expect(
      t
          .widget<ChoiceChip>(
            find.widgetWithText(ChoiceChip, Mn.minuteCount(3)),
          )
          .selected,
      isTrue,
    );
    expect(find.text(Mn.invited('Номин', 3)), findsNothing);
    await t.tap(find.byType(BackButton));
    await wait();
    await wait(5);
    await t.tap(find.text(Mn.decline));
    await wait();
    expect(find.text(Mn.invited('Номин', 3)), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('An online move shows at once and a refused one goes back', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final cloud = FakeCloud();
    cloud.live = {
      ...fakeGame(1),
      'finished_at': null,
      'reason': null,
      'winner': null,
      'rating_delta': null,
      'ply': 0,
      'turn': 'w',
      'white_ms': 300000,
      'black_ms': 300000,
      'turn_started_at': DateTime.now().toUtc().toIso8601String(),
      'draw_from': null,
    };
    await cloud.signIn();
    // functions.invoke биеийг тусдаа isolate-д кодолдог тул бодит хугацаа өгнө.
    Future<void> settle() async {
      for (var i = 0; i < 4; i++) {
        await t.runAsync(
          () => Future.delayed(const Duration(milliseconds: 30)),
        );
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    await t.pumpWidget(MaterialApp(home: OnlineGame(cloud.db, 'g1')));
    await settle();
    Board board() => t.widget<Board>(find.byType(Board));
    List<String> line() => board().pos.line;

    cloud.answer = Completer();
    board().onMove!('e2e4');
    await t.pump();
    expect(line(), ['e2e4']); // сервер хариулаагүй ч нүүчихсэн
    expect(board().onMove, isNull);
    await settle();
    expect(cloud.calls, contains('play-move e2e4'));
    await t.pump(const Duration(seconds: 6)); // хуучин байрлал ирлээ
    await t.pump();
    expect(line(), ['e2e4']);
    board().onPremove!('d2d4');
    cloud.answer!.complete(true);
    await settle();
    expect(line(), ['e2e4']);

    // Өрсөлдөгч нүүхэд урьдчилсан нүүдэл шууд тавигдана, сервер татгалзвал буцна.
    cloud.answer = Completer();
    cloud.liveLine = ['e2e4', 'e7e5'];
    cloud.live = {...cloud.live!, 'ply': 2, 'turn': 'w'};
    await t.pump(const Duration(seconds: 5));
    await settle();
    expect(line(), ['e2e4', 'e7e5', 'd2d4']);
    cloud.answer!.complete(false);
    await settle();
    expect(line(), ['e2e4', 'e7e5']);
    expect(board().onMove, isNotNull);
    expect(find.byType(ErrorText), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  });

  testWidgets('A puzzle move shows before the server has checked it', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final cloud = FakeCloud();
    await cloud.signIn();
    await t.pumpWidget(MaterialApp(home: PuzzleScreen(cloud.db)));
    await t.pumpAndSettle();
    Board board() => t.widget<Board>(find.byType(Board));
    Future<void> play(String move, Finder after) async {
      cloud.hold = Completer();
      board().onMove!(move);
      await t.pump();
      expect(board().pos.line.last, move);
      expect(find.text(Mn.checkingMove), findsOneWidget);
      expect(find.text(Mn.correctMove), findsNothing);
      cloud.hold!.complete();
      await t.pumpAndSettle();
      expect(after, findsOneWidget);
    }

    await play('b1b2', find.text(Mn.failed));
    expect(board().pos.line, ['a2a8']);
    await _tap(t, find.text(Mn.retry));
    cloud.offline = true; // сүлжээ тасарвал нүүдэл буцна
    await play('b1a1', find.byType(ErrorText));
    expect(board().pos.line, ['a2a8']);
    cloud.offline = false;
    await _tap(t, find.text(Mn.retry));
    await play('b1a1', find.text(Mn.solved));
  });

  testWidgets('A recovery link works in a browser that did not request it', (
    t,
  ) async {
    final cloud = FakeCloud(); // шинэ хөтөч: хадгалсан юу ч байхгүй
    final s = cloud.session;
    Future<void> open(String link) async {
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: PasswordRecovery(cloud.db, Uri.parse(link)),
        ),
      );
      await t.pumpAndSettle();
    }

    const page = 'http://fake.test/recover';
    final tokens =
        'access_token=${s['access_token']}&expires_in=3600'
        '&refresh_token=refresh&token_type=bearer';
    for (final bad in [
      '$page?code=old-link',
      '$page#error=access_denied&error_code=otp_expired&error_description=x',
      '$page#$tokens&type=signup',
    ]) {
      await open(bad);
      expect(find.text(Mn.recoveryInvalid), findsOneWidget);
      expect(find.text(Mn.sendRecovery), findsOneWidget);
      expect(cloud.db.auth.currentUser, isNull);
    }
    await open(page);
    expect(find.text(Mn.recoveryInvalid), findsNothing);
    await open('$page#$tokens&type=recovery');
    expect(find.text(Mn.savePassword), findsOneWidget);
    expect(find.text('saruul@example.test'), findsOneWidget);
  });

  testWidgets('Admin form refuses an account without the admin role', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final cloud = FakeCloud();
    await t.pumpWidget(ShatarPlus(db: cloud.db));
    await t.pumpAndSettle();
    await _tab(t, Mn.profile);
    await _tap(t, find.text(Mn.adminRole));
    Future<void> login() async {
      await t.enterText(
        find.widgetWithText(TextField, Mn.email),
        'saruul@example.test',
      );
      await t.enterText(
        find.widgetWithText(TextField, Mn.password),
        'test-only',
      );
      await _tap(t, find.widgetWithText(FilledButton, Mn.login));
    }

    await login();
    expect(find.text(Mn.notAdmin), findsOneWidget);
    expect(cloud.db.auth.currentUser, isNull);
    cloud.admin = true;
    await login();
    expect(find.text(Mn.dashboard), findsWidgets);
    expect(find.text(Mn.adminConsole), findsOneWidget);
  });

  testWidgets('Settings and lessons survive a restart', (t) async {
    t.view.physicalSize = const Size(390, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const ShatarPlus());
    await t.pumpAndSettle();
    await _tab(t, Mn.profile);
    await _tap(t, find.text(Mn.settings));
    for (final s in [
      Mn.showCoordinates,
      Mn.showLegalMoves,
      Mn.autoFlipDefault,
    ]) {
      await _tap(t, find.text(s));
    }
    final lesson = openingLessons[2].setup;
    deviceStore.saveLesson(lesson, true, 2);

    await deviceStore.load(); // апп дахин асах
    expect(deviceStore.coordinates, isFalse);
    expect(deviceStore.legalMoves, isFalse);
    expect(deviceStore.autoFlip, isTrue);
    expect(deviceStore.lessonIndex(lesson, true), 2);
    expect(nextLesson()!.index, 2);
    expect(nextLesson()!.defend, isTrue);

    // Координатгүй самбар. Санамж нь нүүдлийн тэмдгээс тусдаа ажиллана.
    await t.pumpWidget(
      const MaterialApp(home: OpeningScreen(initial: 2, defend: true)),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('2/2'), findsOneWidget);
    final board = find.byType(Board);
    expect(find.descendant(of: board, matching: find.text('a')), findsNothing);
    await _tap(t, find.text(Mn.hint));
    expect(t.widget<Board>(board).hint, isNotNull);
  });

  test('The version shown in the app matches pubspec.yaml', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: ${Mn.appVersion}+'),
    );
  });
}

Future<void> _tab(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _move(WidgetTester t, String from, String to) async {
  for (final s in [from, to]) {
    await _tap(t, find.byKey(ValueKey('square-$s')));
  }
}
