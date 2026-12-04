import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../chess/lesson.dart';
import '../i18n/openings_mn.dart';
import '../mn.dart';
import 'board.dart';
import 'common.dart';

String chapterTime(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

class OpeningLibrary extends StatelessWidget {
  const OpeningLibrary({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(Mn.openings)),
    body: Body([
      const Text(Mn.openingsSub),
      gap,
      for (var i = 0; i < openingLessons.length; i++) ...[
        if (openingLessons[i].videoSecond == null &&
            i > 0 &&
            openingLessons[i - 1].videoSecond != null)
          heading(context, Mn.otherLessons),
        ActionTile(
          Icons.school_outlined,
          openingLessons[i].title,
          [
            if (openingLessons[i].videoSecond case final int s) chapterTime(s),
            openingLessons[i].theme,
          ].join(' · '),
          () => push(context, OpeningScreen(initial: i)),
        ),
      ],
    ]),
  );
}

class OpeningScreen extends StatefulWidget {
  final int initial;
  const OpeningScreen({super.key, required this.initial});
  @override
  State<OpeningScreen> createState() => _OpeningScreenState();
}

class _OpeningScreenState extends State<OpeningScreen> {
  late int lessonIndex;
  late LessonRun run;
  int hints = 0;
  bool wrong = false;
  @override
  void initState() {
    super.initState();
    lessonIndex = widget.initial;
    reset(false);
  }

  void reset(bool defend) {
    run = LessonRun(openingLessons[lessonIndex], defend: defend);
    wrong = false;
    hints = 0;
  }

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

  @override
  Widget build(BuildContext context) {
    final l = run.lesson, d = run.drill;
    final moves = run.pos.notation.take(run.startPly).toList();
    return Scaffold(
      appBar: AppBar(title: const Text(Mn.openings)),
      body: Body([
        heading(context, l.title),
        Text(l.theme),
        gap,
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text(Mn.attack)),
            ButtonSegment(value: true, label: Text(Mn.defend)),
          ],
          selected: {run.defend},
          onSelectionChanged: (s) => setState(() => reset(s.single)),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text(Mn.setupLine),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SelectableText(
                  [
                    for (var i = 0; i < moves.length; i++)
                      if (i.isEven)
                        '${i ~/ 2 + 1}. ${moves[i]} ${i + 1 < moves.length ? moves[i + 1] : ''}',
                  ].join('  '),
                ),
              ),
            ),
          ],
        ),
        gap,
        Text(
          run.done
              ? Mn.lessonDone
              : '${run.black ? Mn.black : Mn.white} · ${Mn.lessonStep} ${run.step + 1}/${d.prompts.length}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(run.done ? d.takeaway : d.prompts[run.step]),
        gap,
        Board(
          run.pos,
          key: ValueKey((lessonIndex, run.defend, run.index)),
          black: run.black,
          hint: hints > 0 && !run.done ? run.expected.substring(0, 2) : null,
          onMove: run.done
              ? null
              : (m) => setState(() {
                  wrong = !run.play(m);
                  if (!wrong) hints = 0;
                }),
        ),
        if (run.index > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '${Mn.moves} · ${run.pos.notation.skip(run.startPly).join("  ")}',
            ),
          ),
        if (wrong) ...[
          gap,
          Text(
            Mn.lessonWrong,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (hints >= 2 && !run.done) ...[
          gap,
          Text(
            '${run.expectedSan}  ·  ${run.expected.substring(0, 2)} → ${run.expected.substring(2, 4)}',
          ),
        ],
        gap,
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            OutlinedButton.icon(
              onPressed: run.index == 0
                  ? null
                  : () => setState(() {
                      run.undo();
                      hints = 0;
                      wrong = false;
                    }),
              icon: const Icon(Icons.undo),
              label: const Text(Mn.undo),
            ),
            if (!run.done)
              OutlinedButton.icon(
                onPressed: hints >= 2 ? null : () => setState(() => hints++),
                icon: const Icon(Icons.lightbulb_outline),
                label: Text(hints == 0 ? Mn.hint : Mn.showMove),
              ),
            if (run.done)
              OutlinedButton(
                onPressed: () => setState(() => reset(run.defend)),
                child: const Text(Mn.restartLesson),
              ),
          ],
        ),
        if (run.done && !run.defend)
          FilledButton(
            onPressed: () => setState(() => reset(true)),
            child: const Text(Mn.defend),
          ),
        if (run.done && run.defend && lessonIndex + 1 < openingLessons.length)
          FilledButton(
            onPressed: () => setState(() {
              lessonIndex++;
              reset(false);
            }),
            child: const Text(Mn.nextLesson),
          ),
        if (l.videoSecond case final int s)
          TextButton.icon(
            onPressed: () => openChapter(s),
            icon: const Icon(Icons.play_circle_outline),
            label: Text('${Mn.videoChapter} · ${chapterTime(s)}'),
          ),
      ]),
    );
  }
}
