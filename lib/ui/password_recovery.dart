// ╔══════════════════════════════════════════════════════════════════╗
// ║ password_recovery.dart — нууц үг сэргээх                         ║
// ║                                                                  ║
// ║ 1. Имэйл оруулж холбоос авна (_requestPage).                     ║
// ║ 2. Холбоосоор орж шинэ нууц үг хадгална (_newPasswordPage).      ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../mn.dart';
import '../data/cloud.dart';
import '../platform/recovery_location_stub.dart'
    if (dart.library.js_interop) '../platform/recovery_location_web.dart';
import 'common.dart';

// ───── БЛОК: Сэргээх хуудас нээх ─────
Future<void> openPasswordRecovery() async {
  final uri = kIsWeb
      ? Uri.base.resolve('/recover')
      : Uri.https('shatarplus.vercel.app', '/recover');
  final opened = await launchUrl(
    uri,
    mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
    webOnlyWindowName: '_self',
  );
  if (!opened) throw StateError('recovery_unavailable');
}

// ═════ ДЭЛГЭЦ ═════
class PasswordRecovery extends StatefulWidget {
  final SupabaseClient db;
  final Uri uri;
  const PasswordRecovery(this.db, this.uri, {super.key});

  @override
  State<PasswordRecovery> createState() => _RecoveryState();
}

class _RecoveryState extends TaskState<PasswordRecovery> {
  // ───── БЛОК: Төлөв ─────
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  String? owner; // холбоосоор орсон хэрэглэгчийн id
  bool sent = false, saved = false; // имэйл явсан, нууц үг хадгалсан эсэх

  // ───── БЛОК: Имэйлийн холбоосын кодыг шалгах ─────
  @override
  void initState() {
    super.initState();
    final uri = widget.uri;
    final code = uri.queryParameters['code'];
    if (code != null || uri.hasQuery || uri.fragment.contains('error')) {
      clearRecoveryLocation();
      run(() async {
        try {
          if (code == null || code.isEmpty) {
            error = Mn.recoveryInvalid;
            return;
          }
          final result = await widget.db.auth.exchangeCodeForSession(code);
          if (result.redirectType != AuthChangeEvent.passwordRecovery.name) {
            error = Mn.recoveryInvalid;
            return;
          }
          owner = result.session.user.id;
        } on AuthException {
          error = Mn.recoveryInvalid;
        }
      });
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  // ───── БЛОК: Сэргээх имэйл илгээх ─────
  Future<void> request() => run(() async {
    final addr = email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(addr)) {
      error = Mn.invalidEmail;
      return;
    }
    try {
      await widget.db.auth.resetPasswordForEmail(
        addr,
        redirectTo: widget.uri.resolve('/recover').toString(),
      );
    } on AuthException catch (e) {
      error = recoveryRequestError(e);
      return;
    }
    sent = true;
  });

  // ───── БЛОК: Шинэ нууц үг хадгалах ─────
  Future<void> save() => run(() async {
    if (owner == null || widget.db.auth.currentUser?.id != owner) {
      owner = null;
      error = Mn.recoveryInvalid;
      return;
    }
    if (password.text.length < 6) {
      error = Mn.newPasswordRule;
      return;
    }
    if (password.text != confirmation.text) {
      error = Mn.passwordMismatch;
      return;
    }
    try {
      await widget.db.auth.updateUser(UserAttributes(password: password.text));
    } on AuthException catch (e) {
      if (e.code == 'same_password' || e.code == 'weak_password') {
        error = e.code == 'same_password'
            ? Mn.differentPassword
            : Mn.newPasswordRule;
        return;
      }
      rethrow;
    }
    if (!mounted) return;
    password.clear();
    confirmation.clear();
    saved = true;
  });

  // ═════ ХУУДАС 1: Имэйл оруулах ═════
  List<Widget> _requestPage() => [
    if (sent) ...[
      const Text(Mn.recoverySent),
      LinkButton(Mn.tryAgain, () => setState(() => sent = false)),
    ] else ...[
      const Text(Mn.recoveryInstructions),
      gap,
      _emailField(),
      gap,
      MainButton(Mn.sendRecovery, busy ? null : request),
    ],
  ];

  // ═════ ХУУДАС 2: Шинэ нууц үг ═════
  List<Widget> _newPasswordPage() => [
    Text(widget.db.auth.currentUser?.email ?? ''),
    gap,
    AutofillGroup(
      child: Column(
        children: [
          _passwordField(password, Mn.newPassword),
          gap,
          _passwordField(
            confirmation,
            Mn.confirmNewPassword,
            onSubmitted: (_) => save(),
          ),
        ],
      ),
    ),
    gap,
    MainButton(Mn.savePassword, busy ? null : save),
  ];

  // ───── БЛОК: Имэйлийн талбар ─────
  Widget _emailField() => TextField(
    controller: email,
    autofocus: true,
    autocorrect: false,
    keyboardType: TextInputType.emailAddress,
    autofillHints: const [AutofillHints.email],
    decoration: const InputDecoration(labelText: Mn.email),
    onSubmitted: (_) => request(),
  );

  // ───── БЛОК: Нууц үгийн талбар ─────
  Widget _passwordField(
    TextEditingController controller,
    String label, {
    ValueChanged<String>? onSubmitted,
  }) => TextField(
    controller: controller,
    obscureText: true,
    autocorrect: false,
    autofillHints: const [AutofillHints.newPassword],
    decoration: InputDecoration(labelText: label),
    onSubmitted: onSubmitted,
  );

  // ───── БЛОК: "Профайл нээх" товч ─────
  Widget _profileButton() {
    // ӨНГӨ
    final textColor = Theme.of(context).colorScheme.primary;

    return LinkButton(
      Mn.openProfile,
      busy
          ? null
          : () => launchUrl(
              widget.uri.resolve('/profile'),
              webOnlyWindowName: '_self',
            ),
      color: textColor,
    );
  }

  // ───── БЛОК: Дэлгэцийг угсрах ─────
  @override
  Widget build(BuildContext context) => AppPage(
    appBar: AppBar(title: const Text(Mn.brand)),
    body: Body([
      heading(context, saved ? Mn.passwordUpdated : Mn.recoverPassword),
      feedback,
      if (!saved) ...(owner == null ? _requestPage() : _newPasswordPage()),
      _profileButton(),
    ]),
  );
}
