import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/cloud.dart';
import '../mn.dart';
import 'common.dart';

DateTime? membershipDate(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toLocal();

String billingDate(DateTime date) =>
    '${date.year}.${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')}';

/// Premium эрх: хэрэглэгч хүсэлт илгээнэ, админ баталгаажуулснаар нээгдэнэ.
class MembershipScreen extends StatefulWidget {
  final SupabaseClient db;
  const MembershipScreen(this.db, {super.key});
  @override
  State<MembershipScreen> createState() => _MembershipState();
}

class _MembershipState extends TaskState<MembershipScreen> {
  final reference = TextEditingController();
  DateTime? until;
  Json? last;
  bool get active => until?.isAfter(DateTime.now()) ?? false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    reference.dispose();
    super.dispose();
  }

  Future<void> load() => run(() async {
    until = membershipDate(await widget.db.rpc('paid_until'));
    final rows = await widget.db
        .from('payment_requests')
        .select('status,reference,submitted_at,valid_until')
        .order('submitted_at', ascending: false)
        .limit(1);
    last = rows.isEmpty ? null : Json.from(rows.first);
  });

  Future<void> submit() => run(() async {
    final text = reference.text.trim();
    if (text.length < 3 || text.length > 100) {
      throw const PostgrestException(message: 'invalid_reference');
    }
    await widget.db.rpc(
      'request_payment',
      params: {'transfer_reference': text},
    );
    reference.clear();
    until = membershipDate(await widget.db.rpc('paid_until'));
    final rows = await widget.db
        .from('payment_requests')
        .select('status,reference,submitted_at,valid_until')
        .order('submitted_at', ascending: false)
        .limit(1);
    last = rows.isEmpty ? null : Json.from(rows.first);
  });

  Widget plan(String title, List<String> items, {bool highlight = false}) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: highlight ? colors.primaryContainer : null,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check, size: 18, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text(item)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pending = !active && last?['status'] == 'pending';
    final rejected = !active && last?['status'] == 'rejected';
    return Scaffold(
      appBar: AppBar(title: const Text(Mn.membership)),
      body: Body([
        heading(context, Mn.premium),
        plan(Mn.freePlan, Mn.freeFeatures),
        plan(Mn.premium, Mn.premiumFeatures, highlight: true),
        gap,
        feedback,
        if (active)
          ActionTile(
            Icons.workspace_premium,
            Mn.paidActive,
            '${Mn.validThrough} ${billingDate(until!.subtract(const Duration(microseconds: 1)))}',
            null,
          )
        else if (pending) ...[
          const ActionTile(
            Icons.hourglass_top,
            Mn.paymentPending,
            Mn.pendingHelp,
            null,
          ),
          OutlinedButton(
            onPressed: busy ? null : load,
            child: const Text(Mn.checkStatus),
          ),
        ] else ...[
          if (rejected) ...[
            Text(
              Mn.rejectedHelp,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            gap,
          ],
          const Text(Mn.paymentHelp),
          gap,
          TextField(
            controller: reference,
            maxLength: 100,
            decoration: const InputDecoration(labelText: Mn.reference),
          ),
          FilledButton(
            onPressed: busy ? null : submit,
            child: const Text(Mn.submitPayment),
          ),
        ],
      ]),
    );
  }
}

/// Админ: хүлээгдэж буй Premium хүсэлтийг батлах эсвэл татгалзах.
class PaymentInbox extends StatefulWidget {
  final SupabaseClient db;
  const PaymentInbox(this.db, {super.key});
  @override
  State<PaymentInbox> createState() => _InboxState();
}

class _InboxState extends TaskState<PaymentInbox> {
  List<Json> rows = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() => run(() async {
    rows = List<Json>.from(await widget.db.rpc('pending_payments'));
  });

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

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      heading(context, Mn.paymentInbox),
      feedback,
      if (rows.isEmpty && !busy) const Text(Mn.noPayments),
      for (final r in rows)
        Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r['username']} · ${r['email']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text('${Mn.reference}: ${r['reference']}'),
                if (membershipDate(r['submitted_at']) case final at?)
                  Text(billingDate(at)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: busy ? null : () => review(r, true),
                      child: const Text(Mn.approve),
                    ),
                    OutlinedButton(
                      onPressed: busy ? null : () => review(r, false),
                      child: const Text(Mn.reject),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      TextButton(
        onPressed: busy ? null : load,
        child: const Text(Mn.checkStatus),
      ),
    ],
  );
}
