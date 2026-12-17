// ╔══════════════════════════════════════════════════════════════════╗
// ║ openings.dart — гарааны урхины хичээлүүд                         ║
// ║                                                                  ║
// ║ OpeningLibrary: ахиц, үргэлжлүүлэх хичээл, бүлгүүд               ║
// ║ OpeningScreen: зорилго → нүүдэл → хариу → тайлбар → төгсгөл      ║
// ║ Агуулга: lib/i18n/openings_mn.dart. Ахиц: data/device_store.dart ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../chess/lesson.dart';
import '../data/device_store.dart';
import '../i18n/openings_mn.dart';
import '../mn.dart';
import 'board.dart';
import 'common.dart';

// ───── БЛОК: Секундийг "5:53" хэлбэрт оруулах ─────
String chapterTime(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

// ───── БЛОК: Хичээлийн ахицыг тооцох ─────
/// Нэг хичээлийн дуусгасан дасгал: урхи тавих, хамгаалах (0–2).
int exercisesDone(OpeningLesson l) => [
  false,
  true,
].where((defend) => deviceStore.lessonDone(l.setup, defend)).length;

bool lessonFinished(OpeningLesson l) => exercisesDone(l) == 2;

/// Үргэлжлүүлэх дасгал: сүүлд үзсэн нь дуусаагүй бол тэр, эс бөгөөс
/// эхний дуусаагүй дасгал. Бүгд дууссан бол null.
({OpeningLesson lesson, int index, bool defend})? nextLesson() {
  final last = openingLessons.indexWhere(
    (l) => l.setup == deviceStore.lastLesson,
  );
  for (final i in [
    if (last >= 0) last,
    for (var i = 0; i < openingLessons.length; i++) i,
  ]) {
    final l = openingLessons[i];
    for (final defend in [if (i == last) deviceStore.lastDefend, false, true]) {
      if (!deviceStore.lessonDone(l.setup, defend)) {
        return (lesson: l, index: i, defend: defend);
      }
    }
  }
  return null;
}

/// Хичээлийн бүлэг. Шинэ хичээл нэмэхэд өөрөө тохирох бүлэгтээ орно.
String lessonGroup(OpeningLesson l) => l.videoSecond == null
    ? Mn.otherLessons
    : RegExp(r'\d{4}').hasMatch(l.theme)
    ? Mn.historicGames
    : Mn.famousTraps;

// ───── БЛОК: Нэг хичээлийн мөр ─────
// Ж: LessonTile(0) — эхний хичээлийг нээдэг мөр
class LessonTile extends StatelessWidget {
  final int index;
  const LessonTile(this.index, {super.key});
  @override
  Widget build(BuildContext context) {
    final lesson = openingLessons[index];
    final done = exercisesDone(lesson);
    return ActionTile(
      done == 2 ? Icons.check_circle_outline : Icons.school_outlined,
      lesson.title,
      '${lesson.theme}\n${done == 2 ? Mn.completed : '$done/2 ${Mn.exercisesDone}'}',
      () => push(context, OpeningScreen(initial: index)),
    );
  }
}

// ═════ ДЭЛГЭЦ 1: Хичээлийн жагсаалт ═════
class OpeningLibrary extends StatelessWidget {
  const OpeningLibrary({super.key});

  // ───── БЛОК: Ахиц ба үргэлжлүүлэх хичээл ─────
  Widget _summary(BuildContext context) {
    final next = nextLesson();
    return InfoCard([
      ProgressRow(
        Mn.openings,
        openingLessons.where(lessonFinished).length,
        openingLessons.length,
      ),
      if (next != null) ...[
        gap,
        const Text(Mn.continueLesson),
        Text(
          '${next.lesson.title} · ${next.defend ? Mn.defend : Mn.attack}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        MainButton(
          deviceStore.lastLesson == null ? Mn.startLesson : Mn.continueAction,
          () => push(
            context,
            OpeningScreen(initial: next.index, defend: next.defend),
          ),
          icon: Icons.play_arrow,
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: deviceStore,
    builder: (context, _) => AppPage(
      gradient: true,
      appBar: AppBar(title: const Text(Mn.lessons)),
      body: Body([
        _summary(context),
        for (final group in [
          Mn.famousTraps,
          Mn.historicGames,
          Mn.otherLessons,
        ]) ...[
          SectionHeading(group),
          for (var i = 0; i < openingLessons.length; i++)
            if (lessonGroup(openingLessons[i]) == group) LessonTile(i),
        ],
      ]),
    ),
  );
}

// ═════ ДЭЛГЭЦ 2: Нэг хичээл ═════
class OpeningScreen extends StatefulWidget {
  final int initial;
  final bool defend; // Хамгаалах дасгалаас эхлэх эсэх
  const OpeningScreen({super.key, required this.initial, this.defend = false});
  @override
  State<OpeningScreen> createState() => _OpeningScreenState();
}

class _OpeningScreenState extends State<OpeningScreen> {
  // ───── БЛОК: Төлөв ─────
  late int lessonIndex; // хэддэх хичээл
  late LessonRun run; // хичээлийн явц (lib/chess/lesson.dart)
  bool started = false; // false бол зорилго, эхлэх байрлалын хуудас
  int hints = 0; // 1: нүд тодорно, 2: нүүдлийг бичнэ
  bool wrong = false; // сүүлийн нүүдэл буруу эсэх
  Timer? replyTimer; // өрсөлдөгчийн хариуг түр хүлээлгэж харуулна

  @override
  void initState() {
    super.initState();
    lessonIndex = widget.initial;
    reset(widget.defend);
  }

  @override
  void dispose() {
    replyTimer?.cancel();
    super.dispose();
  }

  // ───── БЛОК: Дасгал нээх ─────
  // Дутуу орхисон бол хадгалсан алхмаас, үгүй бол зорилгын хуудаснаас эхэлнэ.
  void reset(bool defend, {bool fromStart = false}) {
    replyTimer?.cancel();
    run = LessonRun(openingLessons[lessonIndex], defend: defend);
    final saved = fromStart ? 0 : deviceStore.lessonIndex(run.id, defend);
    run.resume(saved);
    started = saved > 0;
    wrong = false;
    hints = 0;
  }

  // ───── БЛОК: Ахицыг төхөөрөмж дээр хадгалах ─────
  void _save() =>
      deviceStore.saveLesson(run.id, run.defend, run.index, done: run.done);

  // ───── БЛОК: YouTube бичлэг нээх ─────
  // Нээж чадахгүй бол холбоосыг хуулж өгнө.
  Future<void> openChapter(int seconds) async {
    final url = Uri.https('www.youtube.com', '/watch', {
      'v': 'wxH05Q_LybQ',
      't': '${seconds}s',
    });
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    await Clipboard.setData(ClipboardData(text: url.toString()));
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(Mn.linkCopied)));
    }
  }

  // ───── БЛОК: Нүүх, буцаах, дараагийн хичээл ─────
  void move(String m) {
    setState(() {
      wrong = !run.play(m, autoReply: false);
      if (!wrong) hints = 0;
    });
    if (wrong) return;
    _save();
    if (!run.waitingReply) return;
    replyTimer = Timer(const Duration(milliseconds: 700), () {
      setState(run.reply);
      _save();
    });
  }

  void undo() {
    replyTimer?.cancel();
    setState(() {
      run.undo();
      hints = 0;
      wrong = false;
    });
    _save();
  }

  void begin() {
    setState(() => started = true);
    _save();
  }

  void nextLesson() => setState(() {
    lessonIndex++;
    reset(false);
  });

  // ───── БЛОК: "Энэ байрлалд хүрсэн нүүдлүүд" (дарж дэлгэнэ) ─────
  Widget _setupLine() {
    // ӨНГӨ
    final textColor = Theme.of(context).colorScheme.onSurface;

    final moves = run.pos.notation.take(run.startPly).toList();
    final text = [
      for (var i = 0; i < moves.length; i += 2)
        '${i ~/ 2 + 1}. ${moves[i]} ${i + 1 < moves.length ? moves[i + 1] : ''}',
    ].join('  ');
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: const Text(Mn.setupLine),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SelectableText(text, style: TextStyle(color: textColor)),
          ),
        ),
      ],
    );
  }

  // ───── БЛОК: 1. Зорилго ба эхлэх байрлал ─────
  List<Widget> _goalPage() => [
    InfoCard([
      Text(Mn.lessonGoal, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 6),
      Text(run.defend ? Mn.defendGoal : Mn.attackGoal),
      const SizedBox(height: 6),
      Text('${run.black ? Mn.black : Mn.white} ${Mn.sideToMove}.'),
    ]),
    MainButton(Mn.startLesson, begin, icon: Icons.play_arrow),
    gap,
    Text(Mn.startPosition, style: Theme.of(context).textTheme.titleMedium),
    const SizedBox(height: 8),
    Board(run.pos, black: run.black),
    _setupLine(),
  ];

  // ───── БЛОК: 2. Алхам, даалгавар, хариу, 3. Гол санаа ─────
  Widget _task() {
    final d = run.drill;
    final title = Theme.of(context).textTheme.titleMedium;
    final total = d.prompts.length;
    final step = run.step.clamp(0, total - 1);
    return InfoCard([
      if (run.done) ...[
        Text(Mn.lessonDone, style: title),
        const SizedBox(height: 8),
        Text(
          Mn.lessonIdea,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        Text(d.takeaway),
      ] else ...[
        Text(
          '${run.black ? Mn.black : Mn.white} · ${Mn.lessonStep} ${step + 1}/$total',
          style: title,
        ),
        if (run.index > 0) ...[
          const SizedBox(height: 8),
          Text(
            run.waitingReply
                ? '${Mn.correctMove} ${Mn.waiting}…'
                : '${Mn.opponentReply}: ${run.pos.notation.last}',
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        ],
        if (!run.waitingReply) ...[
          const SizedBox(height: 8),
          Text(d.prompts[step]),
        ],
      ],
      const SizedBox(height: 12),
      LinearProgressIndicator(
        value: run.done ? 1 : step / total,
        minHeight: 6,
        borderRadius: BorderRadius.circular(6),
      ),
    ]);
  }

  // ───── БЛОК: Шатрын хөлөг ─────
  Widget _board() => Board(
    run.pos,
    key: ValueKey((lessonIndex, run.defend)),
    black: run.black,
    hint: hints > 0 && !run.done && !run.waitingReply
        ? run.expected.substring(0, 2)
        : null,
    onMove: run.done || run.waitingReply ? null : move,
  );

  // ───── БЛОК: Хийсэн нүүдлүүд ─────
  Widget _playedMoves() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      '${Mn.moves} · ${run.pos.notation.skip(run.startPly).join("  ")}',
    ),
  );

  // ───── БЛОК: Зөв нүүдлийг харуулах текст ─────
  Widget _answer() => Text(
    '${run.expectedSan}  ·  ${run.expected.substring(0, 2)} → ${run.expected.substring(2, 4)}',
  );

  // ───── БЛОК: Товчнууд (буцаах, санамж, дахин давтах) ─────
  Widget _buttons() {
    // ӨНГӨ
    final textColor = Theme.of(context).colorScheme.primary;

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        SecondButton(
          Mn.undo,
          run.index == 0 ? null : undo,
          icon: Icons.undo,
          color: textColor,
        ),
        if (!run.done)
          SecondButton(
            hints == 0 ? Mn.hint : Mn.showMove,
            hints >= 2 || run.waitingReply
                ? null
                : () => setState(() => hints++),
            icon: Icons.lightbulb_outline,
            color: textColor,
          ),
        if (run.done)
          SecondButton(
            Mn.restartLesson,
            () => setState(() => reset(run.defend, fromStart: true)),
            color: textColor,
          ),
      ],
    );
  }

  // ───── БЛОК: Дэлгэцийг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) {
    final l = run.lesson;
    return AppPage(
      gradient: true,
      appBar: AppBar(title: const Text(Mn.lessons)),
      body: Body([
        heading(context, l.title),
        Text(l.theme),
        gap,
        // Урхи тавих эсвэл хамгаалах горим
        ChoiceBar(
          const {false: Mn.attack, true: Mn.defend},
          run.defend,
          (defend) => setState(() => reset(defend)),
        ),
        gap,
        if (!started)
          ..._goalPage()
        else ...[
          _task(),
          _board(),
          if (run.index > 0) _playedMoves(),
          if (wrong) ...[gap, const ErrorText(Mn.lessonWrong)],
          if (hints >= 2 && !run.done && !run.waitingReply) ...[gap, _answer()],
          gap,
          // Урхи тавьж дууссан бол хамгаалах дасгал руу
          if (run.done && !run.defend)
            MainButton(
              Mn.defend,
              () => setState(() => reset(true, fromStart: true)),
              icon: Icons.shield_outlined,
            ),
          // Хамгаалж дууссан бол дараагийн хичээл рүү
          if (run.done && run.defend && lessonIndex + 1 < openingLessons.length)
            MainButton(Mn.nextLesson, nextLesson, icon: Icons.arrow_forward),
          if (run.done) const SizedBox(height: 8),
          _buttons(),
          _setupLine(),
        ],
        if (l.videoSecond case final int s)
          LinkButton(
            '${Mn.videoChapter} · ${chapterTime(s)}',
            () => openChapter(s),
            icon: Icons.play_circle_outline,
          ),
      ]),
    );
  }
}
