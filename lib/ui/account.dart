// ╔══════════════════════════════════════════════════════════════════╗
// ║ account.dart — Профайл хуудас                                    ║
// ║                                                                  ║
// ║ LoginForm: нэвтрэх, бүртгүүлэх форм                              ║
// ║ ProfilePanel: нэр, рейтинг, Premium, гарах товч                  ║
// ║ Хоёул бие даасан: LoginForm(db) гэж хаана ч тавьж болно.         ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/cloud.dart';
import '../mn.dart';
import 'common.dart';
import 'membership.dart';
import 'password_recovery.dart';

// Баталгаажуулах имэйл дээр дарахад буцаж ирэх хаяг.
String? get _redirect => Uri.base.scheme == 'https' || Uri.base.scheme == 'http'
    ? Uri.base.origin
    : null;

// ═════ ХУУДАС: Профайл ═════
// Холболтгүй, нэвтрээгүй, нэвтэрсэн гэсэн гурван байдлын нэгийг харуулна.
class Account extends StatelessWidget {
  final SupabaseClient? db;
  const Account(this.db, {super.key});
  @override
  Widget build(BuildContext context) {
    final db = this.db;
    if (db == null) {
      return Body([heading(context, Mn.profile), const Text(Mn.offlineConfig)]);
    }
    if (db.auth.currentUser == null) {
      return Body([heading(context, Mn.account), LoginForm(db)]);
    }
    return Body([heading(context, Mn.profile), ProfilePanel(db)]);
  }
}

// ═════ БЛОК: Нэвтрэх, бүртгүүлэх форм ═════
class LoginForm extends StatefulWidget {
  final SupabaseClient db;
  const LoginForm(this.db, {super.key});
  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends TaskState<LoginForm> {
  // ───── БЛОК: Төлөв ─────
  final email = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController();
  bool signup = false; // true бол бүртгүүлэх, false бол нэвтрэх
  bool visible = false; // нууц үгийг харуулах эсэх
  bool resend = false; // имэйл дахин илгээх товч гаргах эсэх
  String? info;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  // ───── БЛОК: Талбаруудыг шалгаад сервер рүү илгээх ─────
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
        final result = await widget.db.auth.signUp(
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
        await widget.db.auth.signInWithPassword(
          email: addr,
          password: password.text,
        );
      }
    } on AuthException catch (e) {
      if (e.code == 'email_not_confirmed') resend = true;
      rethrow;
    }
  });

  // ───── БЛОК: Баталгаажуулах имэйлийг дахин илгээх ─────
  Future<void> resendEmail() => run(() async {
    await widget.db.auth.resend(
      type: OtpType.signup,
      email: email.text.trim(),
      emailRedirectTo: _redirect,
    );
    info = Mn.confirmEmail;
  });

  // ───── БЛОК: Нэвтрэх, бүртгүүлэх сонголт ─────
  Widget _modePicker() => ChoiceBar<bool>(
    const {false: Mn.login, true: Mn.signup},
    signup,
    busy
        ? null
        : (v) => setState(() {
            signup = v;
            info = null;
            error = null;
          }),
  );

  // ───── БЛОК: Нэрийн талбар (зөвхөн бүртгүүлэхэд) ─────
  Widget _nameField() => TextField(
    controller: name,
    decoration: const InputDecoration(labelText: Mn.username),
    maxLength: 24,
  );

  // ───── БЛОК: Имэйлийн талбар ─────
  Widget _emailField() => TextField(
    controller: email,
    autocorrect: false,
    keyboardType: TextInputType.emailAddress,
    decoration: const InputDecoration(labelText: Mn.email),
  );

  // ───── БЛОК: Нууц үгийн талбар ─────
  Widget _passwordField() => TextField(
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
  );

  // ───── БЛОК: Формыг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final buttonColor = colors.primary;
    final buttonText = colors.onPrimary;
    final linkColor = colors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _modePicker(),
        gap,
        if (signup) ...[_nameField(), gap],
        _emailField(),
        gap,
        _passwordField(),
        gap,
        feedback,
        MainButton(
          signup ? Mn.signup : Mn.login,
          busy ? null : submit,
          color: buttonColor,
          textColor: buttonText,
        ),
        if (!signup)
          LinkButton(
            Mn.forgotPassword,
            busy ? null : () => run(openPasswordRecovery),
            color: linkColor,
          ),
        if (info != null) ...[gap, Text(info!)],
        if (resend)
          LinkButton(
            Mn.resendEmail,
            busy ? null : resendEmail,
            color: linkColor,
          ),
      ],
    );
  }
}

// ═════ БЛОК: Нэвтэрсэн хэрэглэгчийн мэдээлэл ═════
class ProfilePanel extends StatefulWidget {
  final SupabaseClient db;
  const ProfilePanel(this.db, {super.key});
  @override
  State<ProfilePanel> createState() => _ProfilePanelState();
}

class _ProfilePanelState extends TaskState<ProfilePanel> {
  // ───── БЛОК: Төлөв ─────
  Json? profile; // profiles хүснэгтийн мөр
  DateTime? until; // Premium дуусах хугацаа
  bool get premium => until?.isAfter(DateTime.now()) == true;

  @override
  void initState() {
    super.initState();
    if (widget.db.auth.currentUser != null) load();
  }

  // ───── БЛОК: Профайлыг серверээс унших ─────
  Future<void> load() => run(() async {
    profile = await widget.db
        .from('profiles')
        .select()
        .eq('id', widget.db.auth.currentUser!.id)
        .single();
    until = membershipDate(await widget.db.rpc('paid_until'));
  });

  // ───── БЛОК: Нэр, имэйл, рейтингийн мөр ─────
  Widget _userTile(Json p) {
    // ӨНГӨ
    final background = Theme.of(context).colorScheme.surfaceContainerLow;

    return ActionTile(
      Icons.person_outline,
      p['username'],
      '${widget.db.auth.currentUser?.email ?? ''}\n${Mn.rating}  ${p['rating']}',
      null,
      background: background,
    );
  }

  // ───── БЛОК: Premium мөр ─────
  Widget _premiumTile() {
    // ӨНГӨ
    final background = Theme.of(context).colorScheme.surfaceContainerLow;

    return ActionTile(
      Icons.workspace_premium,
      premium ? Mn.paidActive : Mn.premium,
      premium
          ? '${Mn.validThrough} ${billingDate(until!.subtract(const Duration(microseconds: 1)))}'
          : Mn.premiumSub,
      () async {
        await push(context, MembershipScreen(widget.db));
        if (mounted) await load();
      },
      background: background,
    );
  }

  // ───── БЛОК: Гарах товч ─────
  Widget _logoutButton() {
    // ӨНГӨ
    final textColor = Theme.of(context).colorScheme.primary;

    return LinkButton(
      Mn.logout,
      busy ? null : () => run(() => widget.db.auth.signOut()),
      color: textColor,
    );
  }

  // ───── БЛОК: Хэсгийг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) {
    final p = profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        feedback,
        if (p == null && !busy) SecondButton(Mn.retry, load),
        if (p != null) ...[_userTile(p), _premiumTile()],
        _logoutButton(),
      ],
    );
  }
}
