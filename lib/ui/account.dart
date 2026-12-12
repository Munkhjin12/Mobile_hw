import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/cloud.dart';
import '../chess/position.dart';
import '../mn.dart';
import 'common.dart';
import 'membership.dart';
import 'password_recovery.dart';

String? get _redirect => Uri.base.scheme == 'https' || Uri.base.scheme == 'http'
    ? Uri.base.origin
    : null;

class Account extends StatefulWidget {
  final SupabaseClient? db;
  const Account(this.db, {super.key});
  @override
  State<Account> createState() => _AccountState();
}

class _AccountState extends TaskState<Account> {
  final email = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController();
  bool signup = false, visible = false, resend = false;
  String? info;
  Json? profile;
  DateTime? until;
  @override
  void initState() {
    super.initState();
    if (widget.db?.auth.currentUser != null) load();
  }

  Future<void> load() => run(() async {
    profile = await widget.db!
        .from('profiles')
        .select()
        .eq('id', widget.db!.auth.currentUser!.id)
        .single();
    until = membershipDate(await widget.db!.rpc('paid_until'));
  });
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> submit() => run(() async {
    final addr = email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(addr)) {
      error = Mn.invalidEmail;
      return;
    }
    if (signup && password.text.length < 6) {
      error = Mn.passwordRule;
      return;
    }
    if (signup &&
        (name.text.trim().length < 2 || name.text.trim().length > 24)) {
      error = Mn.usernameRule;
      return;
    }
    info = null;
    try {
      if (signup) {
        final result = await widget.db!.auth.signUp(
          email: addr,
          password: password.text,
          data: {'username': name.text.trim()},
          emailRedirectTo: _redirect,
        );
        if (result.session == null) {
          info = Mn.confirmEmail;
          resend = true;
        }
      } else {
        await widget.db!.auth.signInWithPassword(
          email: addr,
          password: password.text,
        );
      }
    } on AuthException catch (e) {
      if (e.code == 'email_not_confirmed') resend = true;
      rethrow;
    }
  });
  @override
  Widget build(BuildContext context) {
    final db = widget.db;
    if (db == null) {
      return Body([heading(context, Mn.profile), const Text(Mn.offlineConfig)]);
    }
    if (db.auth.currentUser == null) {
      return Body([
        heading(context, Mn.account),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text(Mn.login)),
            ButtonSegment(value: true, label: Text(Mn.signup)),
          ],
          selected: {signup},
          onSelectionChanged: busy
              ? null
              : (v) => setState(() {
                  signup = v.first;
                  info = null;
                  error = null;
                }),
        ),
        gap,
        if (signup) ...[
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: Mn.username),
            maxLength: 24,
          ),
          gap,
        ],
        TextField(
          controller: email,
          autocorrect: false,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: Mn.email),
        ),
        gap,
        TextField(
          controller: password,
          obscureText: !visible,
          onSubmitted: (_) => submit(),
          decoration: InputDecoration(
            labelText: Mn.password,
            suffixIcon: IconButton(
              tooltip: Mn.showPassword,
              icon: Icon(visible ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => visible = !visible),
            ),
          ),
        ),
        gap,
        feedback,
        FilledButton(
          onPressed: busy ? null : submit,
          child: Text(signup ? Mn.signup : Mn.login),
        ),
        if (!signup)
          TextButton(
            onPressed: busy ? null : () => run(openPasswordRecovery),
            child: const Text(Mn.forgotPassword),
          ),
        if (info != null) ...[gap, Text(info!)],
        if (resend)
          TextButton(
            onPressed: busy
                ? null
                : () => run(() async {
                    await db.auth.resend(
                      type: OtpType.signup,
                      email: email.text.trim(),
                      emailRedirectTo: _redirect,
                    );
                    info = Mn.confirmEmail;
                  }),
            child: const Text(Mn.resendEmail),
          ),
      ]);
    }
    final p = profile;
    return Body([
      heading(context, Mn.profile),
      feedback,
      if (p == null && !busy)
        OutlinedButton(onPressed: load, child: const Text(Mn.retry)),
      if (p != null) ...[
        ActionTile(
          Icons.person_outline,
          p['username'],
          '${Mn.rating}  ${p['rating']}',
          null,
        ),
        ActionTile(
          Icons.workspace_premium,
          until?.isAfter(DateTime.now()) == true ? Mn.paidActive : Mn.premium,
          until?.isAfter(DateTime.now()) == true
              ? '${Mn.validThrough} ${billingDate(until!.subtract(const Duration(microseconds: 1)))}'
              : Mn.premiumSub,
          () async {
            await push(context, MembershipScreen(db));
            if (mounted) await load();
          },
        ),
        if (p['is_admin'])
          ActionTile(
            Icons.manage_accounts,
            Mn.admin,
            '${Mn.paymentInbox} · ${Mn.addPuzzle}',
            () => push(context, AdminScreen(db)),
          ),
      ],
      TextButton(
        onPressed: busy ? null : () => run(() => db.auth.signOut()),
        child: const Text(Mn.logout),
      ),
    ]);
  }
}

class AdminScreen extends StatefulWidget {
  final SupabaseClient db;
  const AdminScreen(this.db, {super.key});
  @override
  State<AdminScreen> createState() => _AdminState();
}

class _AdminState extends TaskState<AdminScreen> {
  final fields = List.generate(4, (_) => TextEditingController());
  List<Json> users = [];
  bool more = true, saved = false;
  @override
  void initState() {
    super.initState();
    next();
  }

  Future<void> next() => run(() async {
    final data = List<Json>.from(
      await widget.db.rpc('admin_users', params: {'page_offset': users.length}),
    );
    users.addAll(data);
    more = data.length == 50;
  });
  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> add() => run(() async {
    saved = false;
    final fen = fields[0].text.trim(),
        seq = fields[1].text.trim().split(RegExp(r'\s+')),
        rating = int.tryParse(fields[2].text);
    if (seq.length < 2 || seq.length.isOdd || rating == null || rating < 0) {
      throw const FormatException();
    }
    Position.replay(seq, fen);
    await widget.db.rpc(
      'admin_add_puzzle',
      params: {
        'position_fen': fen,
        'line': seq,
        'difficulty': rating,
        'tags': fields[3].text
            .split(RegExp(r'[,\s]+'))
            .where((s) => s.isNotEmpty)
            .toList(),
      },
    );
    if (mounted) {
      for (final f in fields) {
        f.clear();
      }
      saved = true;
    }
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(Mn.admin)),
    body: Body([
      PaymentInbox(widget.db),
      gap,
      heading(context, Mn.addPuzzle),
      const Text(Mn.adminHelp),
      for (var i = 0; i < 4; i++) ...[
        gap,
        TextField(
          controller: fields[i],
          decoration: InputDecoration(
            labelText: [Mn.fen, Mn.sequence, Mn.rating, Mn.themes][i],
          ),
        ),
      ],
      gap,
      feedback,
      if (saved) const Text(Mn.saved),
      FilledButton(
        onPressed: busy ? null : add,
        child: const Text(Mn.addPuzzle),
      ),
      gap,
      heading(context, Mn.users),
      for (final p in users)
        ListTile(title: Text(p['username']), trailing: Text('${p['rating']}')),
      if (more)
        TextButton(onPressed: busy ? null : next, child: const Text(Mn.older)),
    ]),
  );
}
