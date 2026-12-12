import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../data/auth_store.dart';
import '../widgets/auth_kit.dart';
import '../widgets/settings_kit.dart' show promptText;

class VerifiedPage extends StatefulWidget {
  const VerifiedPage({super.key});

  @override
  State<VerifiedPage> createState() => _VerifiedPageState();
}

class _VerifiedPageState extends State<VerifiedPage> {
  bool _show = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _show = true);
    });
  }

  Future<void> _finish() async {
    if (_busy) return;
    _busy = true;
    try {
      final password = await promptText(
        context,
        title: 'Password baru',
        hint: 'Minimal 6 karakter dan mengandung angka',
        obscure: true,
      );
      if (!mounted || password == null) return;
      if (!AuthStore.validPassword(password)) {
        _message('Password minimal 6 karakter dan mengandung angka.');
        return;
      }
      await AuthStore.instance.resetPassword(password);
      if (!mounted) return;
      _message('Password berhasil diganti.');
      context.go('/login');
    } catch (error) {
      if (mounted) _message(AuthStore.errorMessage(error));
    } finally {
      _busy = false;
    }
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  @override
  void dispose() {
    unawaited(AuthStore.instance.cancelPasswordReset());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      overlays: (s) => [
        authGreeting(s, 'Tabik Pun, selamat\ndatang di KAINARA'),
        ...authTitle(
          s,
          text: 'Proses verifikasi',
          underlineLeft: 68,
          underlineTop: 382,
        ),
        Positioned(
          left: 76 * s,
          top: 400 * s,
          width: 238 * s,
          height: 240 * s,
          child: AnimatedOpacity(
            opacity: _show ? 1 : 0,
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOut,
            child: Image.asset(
              'assets/images/auth_verified.png',
              fit: BoxFit.fill,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
        AuthFooter(
          s: s,
          loginLink: false,
          buttonLabel: 'Atur password baru',
          onButton: _finish,
          onSwitch: () => context.go('/login'),
          onGoogle: () => authSocialMessage(context, 'Google'),
          onFacebook: () => authSocialMessage(context, 'Facebook'),
        ),
      ],
    );
  }
}
