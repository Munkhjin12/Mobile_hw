// ╔══════════════════════════════════════════════════════════════════╗
// ║ openings.dart — гарааны урхины хичээлүүд                         ║
// ║                                                                  ║
// ║ OpeningLibrary: хичээлийн жагсаалт                               ║
// ║ OpeningScreen: нэг хичээлийг алхам алхмаар давтах                ║
// ║ Хичээлийн агуулга: lib/i18n/openings_mn.dart                     ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../chess/lesson.dart';
import '../i18n/openings_mn.dart';
import '../mn.dart';
import 'board.dart';
import 'common.dart';

// ───── БЛОК: Секундийг "5:53" хэлбэрт оруулах ─────
String chapterTime(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

// ───── БЛОК: Нэг хичээлийн мөр ─────
// Ж: LessonTile(0) — эхний хичээлийг нээдэг мөр
class LessonTile extends StatelessWidget {
  final int index;
  const LessonTile(this.index, {super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final background = Theme.of(context).colorScheme.surfaceContainerLow;
    final picked = AppColor.of(context); // сонгосон өнгө
    final iconBackground = tone(context, picked.soft, picked.strong);
    final iconColor = tone(context, picked.strong, picked.soft);

    final lesson = openingLessons[index];
    final second = lesson.videoSecond;
    return ActionTile(
      Icons.school_outlined,
      lesson.title,
      second == null
          ? lesson.theme
          : '${chapterTime(second)} · ${lesson.theme}',
      () => push(context, OpeningScreen(initial: index)),
      background: background,
      iconBackground: iconBackground,
      iconColor: iconColor,
    );
  }
}

// ═════ ДЭЛГЭЦ 1: Хичээлийн жагсаалт ═════
class OpeningLibrary extends StatelessWidget {
  const OpeningLibrary({super.key});

  // Бичлэгтэй хичээлүүд дуусаад "Нэмэлт дасгал" эхлэх газар мөн эсэх.
  bool _startsExtra(int i) =>
      i > 0 &&
      openingLessons[i].videoSecond == null &&
      openingLessons[i - 1].videoSecond != null;

  @override
  Widget build(BuildContext context) => AppPage(
    appBar: AppBar(title: const Text(Mn.openings)),
    body: Body([
      const Text(Mn.openingsSub),
      gap,
      for (var i = 0; i < openingLessons.length; i++) ...[
        if (_startsExtra(i)) heading(context, Mn.otherLessons),
        LessonTile(i),
      ],
    ]),
  );
}

// ═════ ДЭЛГЭЦ 2: Нэг хичээл ═════
class OpeningScreen extends StatefulWidget {
  final int initial;
  const OpeningScreen({super.key, required this.initial});
  @override
  State<OpeningScreen> createState() => _OpeningScreenState();
}

class _OpeningScreenState extends State<OpeningScreen> {
  // ───── БЛОК: Төлөв ─────
  late int lessonIndex; // хэддэх хичээл
  late LessonRun run; // хичээлийн явц (lib/chess/lesson.dart)
  int hints = 0; // 1: нүд тодорно, 2: нүүдлийг бичнэ
  bool wrong = false; // сүүлийн нүүдэл буруу эсэх

  @override
  void initState() {
    super.initState();
    lessonIndex = widget.initial;
    reset(false);
  }

  // ───── БЛОК: Хичээлийг эхнээс нь эхлүүлэх ─────
  void reset(bool defend) {
    run = LessonRun(openingLessons[lessonIndex], defend: defend);
    wrong = false;
    hints = 0;
  }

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
  void move(String m) => setState(() {
    wrong = !run.play(m);
    if (!wrong) hints = 0;
  });

  void undo() => setState(() {
    run.undo();
    hints = 0;
    wrong = false;
  });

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

  // ───── БЛОК: Алхмын дугаар ба даалгавар ─────
  Widget _task() {
    // ӨНГӨ
    final titleColor = Theme.of(context).colorScheme.onSurface;
    final textColor = Theme.of(context).colorScheme.onSurface;

    final d = run.drill;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          run.done
              ? Mn.lessonDone
              : '${run.black ? Mn.black : Mn.white} · ${Mn.lessonStep} ${run.step + 1}/${d.prompts.length}',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(color: titleColor),
        ),
        const SizedBox(height: 8),
        Text(
          run.done ? d.takeaway : d.prompts[run.step],
          style: TextStyle(color: textColor),
        ),
      ],
    );
  }

  // ───── БЛОК: Шатрын хөлөг ─────
  Widget _board() => Board(
    run.pos,
    key: ValueKey((lessonIndex, run.defend, run.index)),
    black: run.black,
    hint: hints > 0 && !run.done ? run.expected.substring(0, 2) : null,
    onMove: run.done ? null : move,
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
            hints >= 2 ? null : () => setState(() => hints++),
            icon: Icons.lightbulb_outline,
            color: textColor,
          ),
        if (run.done)
          SecondButton(
            Mn.restartLesson,
            () => setState(() => reset(run.defend)),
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
      appBar: AppBar(title: const Text(Mn.openings)),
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
        _setupLine(),
        gap,
        _task(),
        gap,
        _board(),
        if (run.index > 0) _playedMoves(),
        if (wrong) ...[gap, const ErrorText(Mn.lessonWrong)],
        if (hints >= 2 && !run.done) ...[gap, _answer()],
        gap,
        _buttons(),
        // Урхи тавьж дууссан бол хамгаалах дасгал руу
        if (run.done && !run.defend)
          MainButton(Mn.defend, () => setState(() => reset(true))),
        // Хамгаалж дууссан бол дараагийн хичээл рүү
        if (run.done && run.defend && lessonIndex + 1 < openingLessons.length)
          MainButton(Mn.nextLesson, nextLesson),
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
