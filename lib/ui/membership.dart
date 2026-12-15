// ╔══════════════════════════════════════════════════════════════════╗
// ║ membership.dart — Premium эрх                                    ║
// ║                                                                  ║
// ║ MembershipScreen: хэрэглэгч Premium хүсэлт илгээнэ.              ║
// ║ PaymentInbox: админ хүсэлтийг батална эсвэл татгалзана.          ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/cloud.dart';
import '../mn.dart';
import 'common.dart';

// ───── БЛОК: Огнооны туслах функцууд ─────
/// Серверийн огноог төхөөрөмжийн цагийн бүсэд хөрвүүлнэ.
DateTime? membershipDate(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toLocal();

/// Огноог "2026.12.15" хэлбэрт оруулна.
String billingDate(DateTime date) =>
    '${date.year}.${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')}';

// ───── БЛОК: Эрхийн карт (Үнэгүй, Premium) ─────
// Ж: PlanCard(Mn.premium, Mn.premiumFeatures, highlight: true)
class PlanCard extends StatelessWidget {
  final String title;
  final List<String> items;
  final bool highlight; // тодотгосон өнгөтэй эсэх
  const PlanCard(this.title, this.items, {this.highlight = false, super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final background = colors.surfaceContainerLow; // энгийн карт
    final highlightBackground = colors.primaryContainer; // Premium карт
    final textColor = colors.onSurface;
    final checkColor = colors.primary;

    return Card(
      elevation: 0,
      color: highlight ? highlightBackground : background,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(color: textColor),
            ),
            const SizedBox(height: 8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check, size: 18, color: checkColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(item, style: TextStyle(color: textColor)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ═════ ДЭЛГЭЦ: Premium эрх ═════
/// Premium эрх: хэрэглэгч хүсэлт илгээнэ, админ баталгаажуулснаар нээгдэнэ.
class MembershipScreen extends StatefulWidget {
  final SupabaseClient db;
  const MembershipScreen(this.db, {super.key});
  @override
  State<MembershipScreen> createState() => _MembershipState();
}

class _MembershipState extends TaskState<MembershipScreen> {
  // ───── БЛОК: Төлөв ─────
  DateTime? until; // Premium дуусах хугацаа
  Json? last; // сүүлд илгээсэн хүсэлт
  bool get active => until?.isAfter(DateTime.now()) ?? false;
  bool get pending => !active && last?['status'] == 'pending';
  bool get rejected => !active && last?['status'] == 'rejected';

  @override
  void initState() {
    super.initState();
    load();
  }

  // ───── БЛОК: Эрх ба сүүлийн хүсэлтийг серверээс унших ─────
  Future<void> fetch() async {
    until = membershipDate(await widget.db.rpc('paid_until'));
    final rows = await widget.db
        .from('payment_requests')
        .select('status,reference,submitted_at,valid_until')
        .order('submitted_at', ascending: false)
        .limit(1);
    last = rows.isEmpty ? null : Json.from(rows.first);
  }

  Future<void> load() => run(fetch);

  // ───── БЛОК: Premium хүсэлт илгээх ─────
  Future<void> submit() => run(() async {
    await widget.db.rpc('request_premium');
    await fetch();
  });

  // ───── БЛОК: Premium идэвхтэй үед ─────
  Widget _activeTile() {
    // ӨНГӨ
    final background = Theme.of(context).colorScheme.surfaceContainerLow;

    return ActionTile(
      Icons.workspace_premium,
      Mn.paidActive,
      '${Mn.validThrough} ${billingDate(until!.subtract(const Duration(microseconds: 1)))}',
      null,
      background: background,
    );
  }

  // ───── БЛОК: Админы хариу хүлээж буй үед ─────
  List<Widget> _pendingArea() => [
    const ActionTile(
      Icons.hourglass_top,
      Mn.paymentPending,
      Mn.pendingHelp,
      null,
    ),
    SecondButton(Mn.checkStatus, busy ? null : load),
  ];

  // ───── БЛОК: Хүсэлт илгээх хэсэг ─────
  List<Widget> _requestArea() {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final buttonColor = colors.primary;
    final buttonText = colors.onPrimary;

    return [
      if (rejected) ...[const ErrorText(Mn.rejectedHelp), gap],
      const Text(Mn.paymentHelp),
      gap,
      MainButton(
        Mn.submitPayment,
        busy ? null : submit,
        color: buttonColor,
        textColor: buttonText,
      ),
    ];
  }

  // ───── БЛОК: Дэлгэцийг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) => AppPage(
    appBar: AppBar(title: const Text(Mn.membership)),
    body: Body([
      heading(context, Mn.premium),
      const PlanCard(Mn.freePlan, Mn.freeFeatures),
      const PlanCard(Mn.premium, Mn.premiumFeatures, highlight: true),
      gap,
      feedback,
      if (active)
        _activeTile()
      else if (pending)
        ..._pendingArea()
      else
        ..._requestArea(),
    ]),
  );
}

// ───── БЛОК: Нэг хүсэлтийн карт (админд) ─────
class RequestCard extends StatelessWidget {
  final Json request;
  final VoidCallback? onApprove, onReject;
  const RequestCard(this.request, {this.onApprove, this.onReject, super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final background = colors.surfaceContainerLow;
    final nameColor = colors.onSurface;
    final approveColor = colors.primary;
    final approveText = colors.onPrimary;
    final rejectColor = colors.primary;

    final r = request;
    return Card(
      color: background,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${r['username']} · ${r['email']}',
              style: TextStyle(fontWeight: FontWeight.bold, color: nameColor),
            ),
            if (r['reference'] != null)
              Text('${Mn.reference}: ${r['reference']}')
            else
              const Text(Mn.premiumRequest),
            if (membershipDate(r['submitted_at']) case final at?)
              Text(billingDate(at)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                MainButton(
                  Mn.approve,
                  onApprove,
                  color: approveColor,
                  textColor: approveText,
                ),
                SecondButton(Mn.reject, onReject, color: rejectColor),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ═════ БЛОК: Premium хүсэлтүүдийн жагсаалт (админд) ═════
/// Админ: хүлээгдэж буй Premium хүсэлтийг батлах эсвэл татгалзах.
class PaymentInbox extends StatefulWidget {
  final SupabaseClient db;
  const PaymentInbox(this.db, {super.key});
  @override
  State<PaymentInbox> createState() => _InboxState();
}

class _InboxState extends TaskState<PaymentInbox> {
  List<Json> rows = []; // хүлээгдэж буй хүсэлтүүд

  @override
  void initState() {
    super.initState();
    load();
  }

  // ───── БЛОК: Хүсэлтүүдийг унших ─────
  Future<void> load() => run(() async {
    rows = List<Json>.from(await widget.db.rpc('pending_payments'));
  });

  // ───── БЛОК: Батлах, татгалзах ─────
  // Батлахдаа Premium дуусах өдрийг сонгоно.
  Future<void> review(Json r, bool approve) async {
    DateTime? expires;
    if (approve) {
      final now = DateTime.now();
      final day = await showDatePicker(
        context: context,
        helpText: Mn.chooseExpiry,
        initialDate: now.add(const Duration(days: 30)),
        firstDate: now,
        lastDate: now.add(const Duration(days: 366 * 2)),
      );
      if (day == null) return;
      // Сонгосон өдрийн төгсгөл хүртэл эрх хүчинтэй.
      expires = DateTime(day.year, day.month, day.day + 1);
    }
    await run(() async {
      await widget.db.rpc(
        'review_payment',
        params: {
          'request_id': r['id'],
          'approve': approve,
          'expires_at': expires?.toUtc().toIso8601String(),
        },
      );
      rows = List<Json>.from(await widget.db.rpc('pending_payments'));
    });
  }

  // ───── БЛОК: Жагсаалтыг угсрах ─────
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      heading(context, Mn.paymentInbox),
      feedback,
      if (rows.isEmpty && !busy) const Text(Mn.noPayments),
      for (final r in rows)
        RequestCard(
          r,
          onApprove: busy ? null : () => review(r, true),
          onReject: busy ? null : () => review(r, false),
        ),
      LinkButton(Mn.checkStatus, busy ? null : load),
    ],
  );
}
