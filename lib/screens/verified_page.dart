import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../data/auth_store.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_kit.dart';

class VerifiedPage extends StatefulWidget {
  const VerifiedPage({super.key});

  @override
  State<VerifiedPage> createState() => _VerifiedPageState();
}

class _VerifiedPageState extends State<VerifiedPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  final _auth = AuthStore.instance;
  bool _busy = false;
  bool _showPassword = false;
  bool _showRepeat = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    unawaited(_auth.cancelPasswordReset());
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _auth.resetPassword(_password.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Password berhasil diganti. Silakan masuk dengan password baru.',
          ),
        ),
      );
      context.go('/login');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AuthStore.errorMessage(error);
      });
    }
  }

  Widget _field({required bool repeat}) {
    final visible = repeat ? _showRepeat : _showPassword;
    final label = repeat ? 'Ulangi password baru' : 'Password baru';
    return TextFormField(
      controller: repeat ? _repeat : _password,
      enabled: !_busy,
      obscureText: !visible,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: repeat ? TextInputAction.done : TextInputAction.next,
      onFieldSubmitted: repeat ? (_) => _save() : null,
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Isi ${label.toLowerCase()}.';
        }
        if (repeat) {
          return value == _password.text ? null : 'Kedua password belum sama.';
        }
        return AuthStore.validPassword(value)
            ? null
            : 'Gunakan minimal 6 karakter dan satu angka.';
      },
      decoration: InputDecoration(
        labelText: label,
        errorMaxLines: 3,
        prefixIcon: const Icon(Icons.lock_outline, color: AuthColors.maroon),
        suffixIcon: IconButton(
          tooltip:
              '${visible ? "Sembunyikan" : "Tampilkan"} ${label.toLowerCase()}',
          onPressed: _busy
              ? null
              : () => setState(() {
                  if (repeat) {
                    _showRepeat = !_showRepeat;
                  } else {
                    _showPassword = !_showPassword;
                  }
                }),
          icon: Icon(
            visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: AuthColors.cream,
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final s = constraints.maxWidth / kAuthW;
                    return Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 415 * s,
                            child: Stack(
                              children: [
                                Positioned.fill(child: AuthHeader(s: s)),
                                authGreeting(
                                  s,
                                  'Tabik Pun, selamat\ndatang di KAINARA',
                                ),
                                Positioned(
                                  left: 26 * s,
                                  top: 344 * s,
                                  child: Text(
                                    'Atur password baru',
                                    style: authText(
                                      19 * s,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(28, 4, 28, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Gunakan minimal 6 karakter dan satu angka.',
                                  style: authText(14),
                                ),
                                const SizedBox(height: 16),
                                _field(repeat: false),
                                const SizedBox(height: 18),
                                _field(repeat: true),
                                if (_error != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Text(
                                      _error!,
                                      style: authText(
                                        14,
                                        color: AuthColors.error,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 26),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AuthColors.maroon,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(0, 50),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                  onPressed: _busy ? null : _save,
                                  child: Text(
                                    _busy ? 'Menyimpan...' : 'Simpan password',
                                  ),
                                ),
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => context.go('/login'),
                                  child: const Text(
                                    'Batal dan kembali ke login',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
