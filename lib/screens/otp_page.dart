import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../data/auth_store.dart';
import '../widgets/auth_kit.dart';

class OtpPage extends StatefulWidget {
  final OtpFlow flow;
  const OtpPage({super.key, required this.flow});

  @override
  State<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends State<OtpPage> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  Timer? _timer;
  int _left = 60;
  bool _busy = false;
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _left = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() {
        if (_left > 0) {
          _left--;
        } else {
          t.cancel();
        }
      });
    });
  }

  void _onChanged() => setState(() => _wrong = false);

  Future<void> _verify() async {
    if (_busy) return;
    if (_ctrl.text.length != 6) {
      _showError('Masukkan 6 digit kode verifikasi.');
      return;
    }
    _busy = true;
    try {
      await AuthStore.instance.verify(widget.flow, _ctrl.text);
      if (!mounted) {
        if (widget.flow.purpose == OtpPurpose.reset) {
          await AuthStore.instance.cancelPasswordReset();
        }
        return;
      }
      FocusScope.of(context).unfocus();
      if (widget.flow.purpose == OtpPurpose.reset) {
        context.pushReplacement('/verified', extra: widget.flow);
      } else {
        context.go('/');
      }
    } catch (error) {
      if (mounted) _showError(AuthStore.errorMessage(error));
    } finally {
      _busy = false;
    }
  }

  Future<void> _resend() async {
    if (_busy || _left != 0) return;
    _busy = true;
    try {
      await AuthStore.instance.resend(widget.flow);
      if (!mounted) return;
      setState(() {
        _ctrl.clear();
        _wrong = false;
        _startTimer();
      });
    } catch (error) {
      if (mounted) _showError(AuthStore.errorMessage(error));
    } finally {
      _busy = false;
    }
  }

  void _showError(String message) {
    setState(() => _wrong = true);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final timer = '${_left ~/ 60}:${(_left % 60).toString().padLeft(2, '0')}';
    return AuthScaffold(
      overlays: (s) => [
        authGreeting(s, 'Tabik Pun, selamat\ndatang di KAINARA'),
        ...authTitle(
          s,
          text: 'kode OTP',
          left: 34,
          underlineLeft: 37,
          underlineTop: 383,
        ),
        authDesc(
          s,
          'Silakan masukkan 6 digit kode verifikasi yang telah dikirimkan ke email terdaftar anda.',
          391.5,
        ),
        AuthOtpField(
          s: s,
          controller: _ctrl,
          focus: _focus,
          wrong: _wrong,
          onChanged: _onChanged,
        ),
        Positioned(
          left: 58 * s,
          top: 529.5 * s,
          child: Text(
            'Tidak menerima kode?',
            style: authText(11, color: AuthColors.smallGray, height: 1),
          ),
        ),
        Positioned(
          right: 60 * s,
          top: 529.5 * s,
          child: GestureDetector(
            onTap: _left == 0 ? _resend : null,
            child: Text(
              _left == 0 ? 'Kirim ulang' : 'Kirim ulang ($timer)',
              style: authText(
                10.5,
                color: AuthColors.maroon,
                weight: FontWeight.w600,
                height: 1,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ),
        AuthFooter(
          s: s,
          loginLink: false,
          buttonLabel: 'Verifikasi kode',
          onButton: _verify,
          onSwitch: () => context.go('/login'),
          onGoogle: () => authSocialMessage(context, 'Google'),
          onFacebook: () => authSocialMessage(context, 'Facebook'),
        ),
      ],
    );
  }
}
