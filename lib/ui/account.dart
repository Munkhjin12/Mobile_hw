// ╔══════════════════════════════════════════════════════════════════╗
// ║ account.dart — Профайл хуудасны нэвтрэх хэсэг                    ║
// ║                                                                  ║
// ║ AccountPanel: зочин бол LoginForm, нэвтэрсэн бол ProfilePanel    ║
// ║ LoginForm: Тоглогч / Админ сонголт                               ║
// ║ AuthCard: нэвтрэх, нууц үг сэргээх дэлгэцийн нийтлэг карт        ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../mn.dart';
import 'app_scope.dart';
import 'common.dart';
import 'password_recovery.dart';
import 'profile.dart';

// Баталгаажуулах имэйл дээр дарахад буцаж ирэх хаяг.
String? get _redirect => Uri.base.scheme == 'https' || Uri.base.scheme == 'http'
    ? Uri.base.origin
    : null;

// Бүтэн дэлгэц хэрэгтэй бол Account(db), өөр Body дотор зөөх бол AccountPanel(db).
class Account extends StatelessWidget {
  final SupabaseClient? db;
  const Account(this.db, {super.key});

  @override
  Widget build(BuildContext context) =>
      GradientBackground(child: Body([AccountPanel(db)]));
}

// Холболтгүй, нэвтрээгүй, нэвтэрсэн төлөвийг шалгаад тохирох блокийг үзүүлнэ.
class AccountPanel extends StatelessWidget {
  final SupabaseClient? db;
  const AccountPanel(this.db, {super.key});

  @override
  Widget build(BuildContext context) {
    final db = this.db;
    return BlockGroup([
      if (db == null) ...[
        const SectionHeading(Mn.profile),
        const Text(Mn.offlineConfig),
        gap,
      ] else if (db.auth.currentUser == null) ...[
        LoginForm(db),
        gap,
      ] else
        ProfilePanel(db),
      // Хичээлийн ахиц, тохиргоо нь бүртгэлгүй үед ч ажиллана.
      if (db?.auth.currentUser == null) ...[
        const LessonProgress(),
        const SettingsTile(),
      ],
    ]);
  }
}

// ───── БЛОК: Нэвтрэх дэлгэцийн карт ─────
// Лого, гарчиг, тайлбарын доор формын блокууд орно.
class AuthCard extends StatelessWidget {
  final String title;
  final String? help;
  final List<Widget> children;
  const AuthCard(this.title, this.children, {this.help, super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: InfoCard([
      const SizedBox(height: 8),
      const Center(child: BrandLogo()),
      gap,
      Text(
        title,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      if (help != null) ...[
        const SizedBox(height: 8),
        Text(help!, textAlign: TextAlign.center),
      ],
      const SizedBox(height: 20),
      ...children,
    ]),
  );
}

// ───── БЛОК: Нууц үгийн талбар (харуулах товчтой) ─────
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final bool isNew; // шинэ нууц үг эсэх (autofill-д хэрэгтэй)
  final VoidCallback? onSubmitted;
  const PasswordField(
    this.controller, {
    this.label = Mn.password,
    this.isNew = false,
    this.onSubmitted,
    super.key,
  });
  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool visible = false;
  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.controller,
    obscureText: !visible,
    autocorrect: false,
    enableSuggestions: false,
    autofillHints: [
      widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
    ],
    onSubmitted: (_) => widget.onSubmitted?.call(),
    decoration: InputDecoration(
      labelText: widget.label,
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
        tooltip: visible ? Mn.hidePassword : Mn.showPassword,
        icon: Icon(visible ? Icons.visibility_off : Icons.visibility),
        onPressed: () => setState(() => visible = !visible),
      ),
    ),
  );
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
  bool adminMode = false; // сонгосон хэсэг: Тоглогч эсвэл Админ
  bool signup = false; // true бол бүртгүүлэх, false бол нэвтрэх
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
    if (adminMode) {
      // Эрхийг серверийн profiles.is_admin-аар шалгана (main.dart, loginAdmin).
      error = await AppScope.of(context).loginAdmin(addr, password.text);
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

  // ───── БЛОК: Формын горим солих ─────
  void _switch({bool admin = false, bool signup = false}) => setState(() {
    adminMode = admin;
    this.signup = signup;
    info = null;
    error = null;
    resend = false;
    password.clear();
  });

  // ───── БЛОК: Тоглогч, Админ сонголт ─────
  Widget _rolePicker() => ChoiceBar<bool>(
    const {false: Mn.playerRole, true: Mn.adminRole},
    adminMode,
    busy ? null : (admin) => _switch(admin: admin),
  );

  // ───── БЛОК: Нэрийн талбар (зөвхөн бүртгүүлэхэд) ─────
  Widget _nameField() => TextField(
    controller: name,
    maxLength: 24,
    decoration: const InputDecoration(
      labelText: Mn.username,
      prefixIcon: Icon(Icons.person_outline),
    ),
  );

  // ───── БЛОК: Имэйлийн талбар ─────
  Widget _emailField() => TextField(
    controller: email,
    autocorrect: false,
    keyboardType: TextInputType.emailAddress,
    autofillHints: const [AutofillHints.email],
    decoration: const InputDecoration(
      labelText: Mn.email,
      prefixIcon: Icon(Icons.mail_outline),
    ),
  );

  // ───── БЛОК: Илгээх товч (хүлээж байхад эргэлдэнэ) ─────
  Widget _submitButton(String label) => FilledButton(
    onPressed: busy ? null : submit,
    child: busy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              semanticsLabel: Mn.busy,
            ),
          )
        : Text(label),
  );

  // ───── БЛОК: Формыг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) => BlockGroup([
    const SizedBox(height: 8),
    _rolePicker(),
    AuthCard(
      adminMode
          ? Mn.adminLogin
          : signup
          ? Mn.signup
          : Mn.welcome,
      help: adminMode ? Mn.adminLoginHelp : Mn.playerLoginHelp,
      [
        AutofillGroup(
          child: BlockGroup([
            if (signup) ...[_nameField(), const SizedBox(height: 8)],
            _emailField(),
            gap,
            PasswordField(password, isNew: signup, onSubmitted: submit),
          ]),
        ),
        gap,
        if (error != null) ...[ErrorText(error!), gap],
        _submitButton(signup ? Mn.signup : Mn.login),
        if (info != null) ...[gap, Text(info!)],
        if (resend) LinkButton(Mn.resendEmail, busy ? null : resendEmail),
        if (!signup)
          LinkButton(
            Mn.forgotPassword,
            busy ? null : () => run(openPasswordRecovery),
          ),
        if (!adminMode)
          LinkButton(
            signup ? Mn.haveAccount : Mn.noAccount,
            busy ? null : () => _switch(signup: !signup),
          ),
      ],
    ),
  ]);
}
