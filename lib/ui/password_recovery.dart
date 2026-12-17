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
import 'account.dart';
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

  // ───── БЛОК: Имэйлийн холбоосыг шалгах ─────
  // Зөв холбоос: /recover#access_token=…&type=recovery. Аль ч хөтөч дээр
  // нээгдэнэ. Хугацаа дууссан эсвэл ашигласан холбоос #error=…-тэй ирнэ.
  @override
  void initState() {
    super.initState();
    final uri = widget.uri;
    if (!uri.hasQuery && !uri.fragment.contains('=')) return;
    clearRecoveryLocation(); // нууц мэдээллийг хаягийн мөрөөс арилгана
    run(() async {
      try {
        if (Uri.splitQueryString(uri.fragment)['type'] != 'recovery') {
          error = Mn.recoveryInvalid;
          return;
        }
        final result = await widget.db.auth.getSessionFromUrl(uri);
        owner = result.session.user.id;
      } on AuthRetryableFetchException {
        rethrow; // сүлжээний алдаа
      } on AuthException {
        error = Mn.recoveryInvalid;
      }
    });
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
          PasswordField(password, label: Mn.newPassword, isNew: true),
          gap,
          PasswordField(
            confirmation,
            label: Mn.confirmNewPassword,
            isNew: true,
            onSubmitted: save,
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
    decoration: const InputDecoration(
      labelText: Mn.email,
      prefixIcon: Icon(Icons.mail_outline),
    ),
    onSubmitted: (_) => request(),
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
    gradient: true,
    body: Body([
      AuthCard(saved ? Mn.passwordUpdated : Mn.recoverPassword, [
        feedback,
        if (!saved) ...(owner == null ? _requestPage() : _newPasswordPage()),
        _profileButton(),
      ]),
    ]),
  );
}
