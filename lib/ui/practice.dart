// ╔══════════════════════════════════════════════════════════════════╗
// ║ practice.dart — өргийн шинжилгээ                                 ║
// ║                                                                  ║
// ║ AnalyzeButton: шинжлэх товч   AnalysisScreen: шинжилгээний үр дүн║
// ║ showLimit: эрх дууссан цонх   Бодлого: lib/ui/puzzles.dart       ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/cloud.dart';
import '../mn.dart';
import '../chess/engine.dart';
import 'account.dart';
import 'membership.dart';
import 'common.dart';

// ───── БЛОК: "Өргөө шинжлэх" товч ─────
// Ж: AnalyzeButton(db, pos.line). Нэвтрэлт, өдрийн эрхийг өөрөө шалгана.
class AnalyzeButton extends StatefulWidget {
  final SupabaseClient? db;
  final List<String> line;
  const AnalyzeButton(this.db, this.line, {super.key});
  @override
  State<AnalyzeButton> createState() => _AnalyzeButtonState();
}

class _AnalyzeButtonState extends TaskState<AnalyzeButton> {
  String? id; // шинжилгээний id, дахин дарахад эрх хасахгүй

  Future<void> analyze() => run(() async {
    final db = widget.db;
    if (db?.auth.currentUser == null) {
      await push(
        context,
        AppPage(
          appBar: AppBar(title: const Text(Mn.profile)),
          body: Account(db),
        ),
      );
      return;
    }
    if (id == null) {
      final t = await quota(db!, 'analysis');
      if (!mounted) return;
      if (!t['allowed']) {
        await showLimit(context, db);
        return;
      }
      id = t['ticket'];
    }
    if (mounted) {
      await push(context, AnalysisScreen(db!, id!, List.of(widget.line)));
    }
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final buttonColor = colors.secondaryContainer;
    final buttonText = colors.onSecondaryContainer;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        feedback,
        MainButton(
          Mn.analyze,
          busy || widget.line.isEmpty ? null : analyze,
          icon: Icons.show_chart,
          color: buttonColor,
          textColor: buttonText,
        ),
      ],
    );
  }
}

// ───── БЛОК: Үнэлгээний график ─────
// Ж: ScoreChart([0, 40, -120]). Эерэг тоо нь цагаан давуу гэсэн үг.
class ScoreChart extends StatelessWidget {
  final List<double> scores;
  const ScoreChart(this.scores, {super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final lineColor = Theme.of(context).colorScheme.primary;

    return SizedBox(
      height: 132,
      child: CustomPaint(painter: _Chart(scores, lineColor)),
    );
  }
}

// ───── БЛОК: Нэг нүүдлийн үнэлгээний мөр ─────
class MoveGrade extends StatelessWidget {
  final Json row;
  const MoveGrade(this.row, {super.key});

  static const names = {
    'best': Mn.best,
    'good': Mn.good,
    'inaccuracy': Mn.inaccuracy,
    'mistake': Mn.mistake,
    'blunder': Mn.blunder,
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ: үнэлгээ бүрийн текстийн өнгө
    final gradeColors = {
      'best': colors.onSurfaceVariant,
      'good': colors.onSurfaceVariant,
      'inaccuracy': colors.onSurfaceVariant,
      'mistake': colors.onSurfaceVariant,
      'blunder': colors.onSurfaceVariant,
    };

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text("${row['ply']}.  ${row['san']}"),
      subtitle: Text('${Mn.expected} · ${row['best']}'),
      trailing: Text(
        names[row['grade']]!,
        style: TextStyle(color: gradeColors[row['grade']]),
      ),
    );
  }
}

// ═════ ДЭЛГЭЦ 2: Өргийн шинжилгээ ═════
class AnalysisScreen extends StatefulWidget {
  final SupabaseClient db;
  final String id;
  final List<String> line;
  const AnalysisScreen(this.db, this.id, this.line, {super.key});
  @override
  State<AnalysisScreen> createState() => _AnalysisState();
}

class _AnalysisState extends TaskState<AnalysisScreen> {
  // ───── БЛОК: Төлөв ─────
  List<Json> rows = []; // нүүдэл бүрийн үнэлгээ
  bool saved = false; // серверт хадгалсан эсэх

  @override
  void initState() {
    super.initState();
    analyze();
  }

  // ───── БЛОК: Шинжилгээ хийх ─────
  // Өмнө хадгалсан бол түүнийг уншина. Үгүй бол нүүдэл бүрийг төхөөрөмж
  // дээр бодож (lib/chess/engine.dart), дараа нь серверт хадгална.
  Future<void> analyze() => run(() async {
    final record = await widget.db
        .from('analyses')
        .select('report')
        .eq('id', widget.id)
        .single();
    if (!mounted) return;
    final existing = record['report'];
    if (existing is Map && existing['rows'] is List) {
      rows = List<Json>.from(existing['rows']);
      saved = true;
      return;
    }
    for (var i = rows.length; i < widget.line.length; i++) {
      final row = await compute(analyzePly, {
        'moves': widget.line.sublist(0, i),
        'played': widget.line[i],
      });
      if (!mounted) return;
      setState(() => rows.add(row));
      await Future<void>.delayed(Duration.zero);
    }
    await widget.db
        .from('analyses')
        .update({
          'report': {'line': widget.line, 'rows': rows},
        })
        .eq('id', widget.id);
    saved = true;
  });

  // ───── БЛОК: Дэлгэцийг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) => AppPage(
    appBar: AppBar(title: const Text(Mn.analysis)),
    body: Body([
      heading(context, Mn.graph),
      const Text(Mn.analysisHint),
      gap,
      ScoreChart([
        0,
        for (final r in rows) (r['whiteScore'] as num).toDouble(),
      ]),
      gap,
      feedback,
      if (busy) Text('${Mn.analyzing} · ${rows.length}/${widget.line.length}'),
      if (!busy && !saved) LinkButton(Mn.retry, analyze),
      for (final r in rows) MoveGrade(r),
    ]),
  );
}

// ───── БЛОК: Графикийн шугамыг зурах ─────
class _Chart extends CustomPainter {
  final List<double> scores;
  final Color color;
  _Chart(this.scores, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height / 2;
    final axis = Paint()..color = color.withValues(alpha: .3);
    canvas.drawLine(Offset(0, h), Offset(size.width, h), axis);
    if (scores.length < 2) return;
    final path = Path();
    for (var i = 0; i < scores.length; i++) {
      final x = i * size.width / (scores.length - 1),
          y = h - h * scores[i].clamp(-600, 600) / 600;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_Chart old) =>
      old.scores.length != scores.length || color != old.color;
}

// ───── БЛОК: "Өнөөдрийн эрх дууслаа" цонх ─────
/// Үнэгүй өдрийн хязгаар дууссан үед Premium хүсэлт рүү чиглүүлнэ.
Future<void> showLimit(BuildContext context, SupabaseClient db) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text(Mn.limitReached),
      content: const Text(Mn.limitHelp),
      actions: [
        LinkButton(Mn.close, () => Navigator.pop(ctx, false)),
        MainButton(Mn.premium, () => Navigator.pop(ctx, true)),
      ],
    ),
  );
  if (go == true && context.mounted) await push(context, MembershipScreen(db));
}

// ───── БЛОК: Шинжилгээ нээх үйлдэл ─────
/// Дүнгийн цонхноос шууд шинжилгээ нээх. Нэвтрээгүй бол профайл, хязгаар дууссан бол Premium руу чиглүүлнэ.
Future<void> openAnalysis(
  BuildContext context,
  SupabaseClient? db,
  List<String> line,
) async {
  if (line.isEmpty) return;
  if (db == null || db.auth.currentUser == null) {
    await push(
      context,
      AppPage(
        appBar: AppBar(title: const Text(Mn.profile)),
        body: Account(db),
      ),
    );
    return;
  }
  try {
    final t = await quota(db, 'analysis');
    if (!context.mounted) return;
    if (!t['allowed']) {
      await showLimit(context, db);
      return;
    }
    await push(context, AnalysisScreen(db, t['ticket'], List.of(line)));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message(e))));
    }
  }
}
