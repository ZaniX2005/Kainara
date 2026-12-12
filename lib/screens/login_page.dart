import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../data/auth_store.dart';
import '../widgets/auth_kit.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true;

  bool _emptyEmail = false;
  bool _invalidEmail = false;
  String? _loginError;

  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  void _clearErrors() {
    if (_emptyEmail || _invalidEmail || _loginError != null) {
      setState(() {
        _emptyEmail = false;
        _invalidEmail = false;
        _loginError = null;
      });
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _email.text.trim();
    setState(() {
      _emptyEmail = email.isEmpty;
      _invalidEmail = email.isNotEmpty && !AuthStore.validEmail(email);
      _loginError = _pass.text.isEmpty ? 'Masukkan password Anda.' : null;
    });
    if (_emptyEmail || _invalidEmail || _loginError != null) return;
    _busy = true;
    try {
      await AuthStore.instance.login(email, _pass.text);
      if (mounted) context.go('/');
    } catch (error) {
      if (!mounted) return;
      setState(() => _loginError = AuthStore.errorMessage(error));
      if (error is AuthException && error.code == 'email_not_confirmed') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Email Anda belum terverifikasi.'),
            action: SnackBarAction(
              label: 'Kirim OTP',
              onPressed: () => _resend(email),
            ),
          ),
        );
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _resend(String email) async {
    if (!mounted || _busy) return;
    final flow = OtpFlow(purpose: OtpPurpose.register, email: email);
    _busy = true;
    try {
      await AuthStore.instance.resend(flow);
      if (mounted) context.push('/otp', extra: flow);
    } catch (error) {
      if (mounted) setState(() => _loginError = AuthStore.errorMessage(error));
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      overlays: (s) => [
        authGreeting(s, 'Tabik Pun, selamat\ndatang di KAINARA'),
        ...authTitle(s, text: 'Sign In', big: true),
        authLabel(s, 'Email', 429),
        authLabel(s, 'Password', 503),
        AuthInput(
          s: s,
          lineTop: 485.5,
          controller: _email,
          hint: 'Masukkan email anda',
          hintOverride: _emptyEmail ? 'Sihlakan isi email anda!' : null,
          hintError: _emptyEmail,
          filledError: _invalidEmail,
          icon: 'assets/images/icon_mail.png',
          iconTop: 457,
          iconWidth: 20,
          iconHeight: 20,
          keyboard: TextInputType.emailAddress,
          inputWidth: 254,
          onChanged: _clearErrors,
        ),
        if (_invalidEmail) ...[
          Positioned(
            left: 327 * s,
            top: 455 * s,
            width: 22 * s,
            height: 22 * s,
            child: Image.asset(
              'assets/images/icon_error.png',
              fit: BoxFit.fill,
              filterQuality: FilterQuality.high,
            ),
          ),
          authError(
            s,
            'Email yang Anda masukkan tidak valid',
            488.5,
            left: 29,
            width: 286,
          ),
        ],
        AuthInput(
          s: s,
          lineTop: 559.5,
          controller: _pass,
          hint: 'Masukkan password anda',
          obscure: _hide,
          hintError: false,
          icon: 'assets/images/icon_lock.png',
          iconTop: 527,
          iconWidth: 20,
          iconHeight: 24,
          inputWidth: 240,
          onChanged: _clearErrors,
          eye: authEye(
            s,
            closed: _hide,
            lineTop: 559.5,
            onTap: () => setState(() => _hide = !_hide),
          ),
        ),
        if (_loginError != null) ...[
          Positioned(
            left: 29 * s,
            top: 566 * s,
            width: 22 * s,
            height: 22 * s,
            child: Image.asset(
              'assets/images/icon_error.png',
              fit: BoxFit.fill,
              filterQuality: FilterQuality.high,
            ),
          ),
          authError(s, _loginError!, 565.5, left: 63, width: 288),
        ],
        authForgotLink(
          s,
          top: _loginError != null ? 598.5 : 573.5,
          right: _loginError != null ? 45 : 55,
          onTap: () => context.push('/forgot'),
        ),
        AuthFooter(
          s: s,
          loginLink: true,
          onButton: _submit,
          onSwitch: () => context.go('/register'),
          onGoogle: () => authSocialMessage(context, 'Google'),
          onFacebook: () => authSocialMessage(context, 'Facebook'),
        ),
      ],
    );
  }
}
