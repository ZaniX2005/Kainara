import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../data/auth_store.dart';
import '../widgets/auth_kit.dart';

class ForgotPage extends StatefulWidget {
  const ForgotPage({super.key});

  @override
  State<ForgotPage> createState() => _ForgotPageState();
}

class _ForgotPageState extends State<ForgotPage> {
  final _email = TextEditingController();
  String? _err;

  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _email.text.trim();
    if (!AuthStore.validEmail(email)) {
      setState(() => _err = 'Masukkan alamat email yang valid.');
      return;
    }
    _busy = true;
    try {
      await AuthStore.instance.requestPasswordReset(email);
      if (mounted) {
        context.push(
          '/otp',
          extra: OtpFlow(purpose: OtpPurpose.reset, email: email),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _err = AuthStore.errorMessage(error));
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      overlays: (s) => [
        authGreeting(s, 'Tabik Pun, selamat\ndatang di KAINARA'),
        ...authTitle(
          s,
          text: 'Lupa Password',
          underlineLeft: 33,
          underlineTop: 383,
        ),
        authDesc(
          s,
          'Silakan masukkan email terdaftar untuk menerima petunjuk reset kata sandi akun Anda.',
          391.5,
        ),
        AuthInput(
          s: s,
          lineTop: 504.5,
          controller: _email,
          hint: 'Masukkan alamat email anda',
          hintError: false,
          icon: 'assets/images/icon_mail.png',
          iconTop: 476,
          iconWidth: 20,
          iconHeight: 20,
          keyboard: TextInputType.emailAddress,
          inputWidth: 286,
          onChanged: () {
            if (_err != null) setState(() => _err = null);
          },
        ),
        if (_err != null) authError(s, _err!, 510, left: 29, width: 286),
        AuthFooter(
          s: s,
          loginLink: false,
          buttonLabel: 'Kirim kode',
          onButton: _submit,
          onSwitch: () => context.go('/login'),
          onGoogle: () => authSocialMessage(context, 'Google'),
          onFacebook: () => authSocialMessage(context, 'Facebook'),
        ),
      ],
    );
  }
}
