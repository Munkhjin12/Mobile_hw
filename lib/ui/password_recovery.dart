import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../mn.dart';
import '../data/cloud.dart';
import '../platform/recovery_location_stub.dart'
    if (dart.library.js_interop) '../platform/recovery_location_web.dart';
import 'common.dart';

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

class PasswordRecovery extends StatefulWidget {
  final SupabaseClient db;
  final Uri uri;
  const PasswordRecovery(this.db, this.uri, {super.key});

  @override
  State<PasswordRecovery> createState() => _RecoveryState();
}

class _RecoveryState extends TaskState<PasswordRecovery> {
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  String? owner;
  bool sent = false, saved = false;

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

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(Mn.brand)),
    body: Body([
      heading(context, saved ? Mn.passwordUpdated : Mn.recoverPassword),
      feedback,
      if (!saved && owner == null) ...[
        if (sent)
          const Text(Mn.recoverySent)
        else ...[
          const Text(Mn.recoveryInstructions),
          gap,
          TextField(
            controller: email,
            autofocus: true,
            autocorrect: false,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: Mn.email),
            onSubmitted: (_) => request(),
          ),
          gap,
          FilledButton(
            onPressed: busy ? null : request,
            child: const Text(Mn.sendRecovery),
          ),
        ],
        if (sent)
          TextButton(
            onPressed: () => setState(() => sent = false),
            child: const Text(Mn.tryAgain),
          ),
      ],
      if (!saved && owner != null) ...[
        Text(widget.db.auth.currentUser?.email ?? ''),
        gap,
        AutofillGroup(
          child: Column(
            children: [
              TextField(
                controller: password,
                obscureText: true,
                autocorrect: false,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(labelText: Mn.newPassword),
              ),
              gap,
              TextField(
                controller: confirmation,
                obscureText: true,
                autocorrect: false,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(
                  labelText: Mn.confirmNewPassword,
                ),
                onSubmitted: (_) => save(),
              ),
            ],
          ),
        ),
        gap,
        FilledButton(
          onPressed: busy ? null : save,
          child: const Text(Mn.savePassword),
        ),
      ],
      TextButton(
        onPressed: busy
            ? null
            : () => launchUrl(
                widget.uri.resolve('/profile'),
                webOnlyWindowName: '_self',
              ),
        child: const Text(Mn.openProfile),
      ),
    ]),
  );
}
