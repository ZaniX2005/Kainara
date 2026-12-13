import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../models/scan_record.dart';
import '../services/scan_api.dart';
import '../widgets/scan_summary.dart';
import '../widgets/skin_choice_dialog.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/asset_img.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final _picker = ImagePicker();
  Uint8List? _bytes;
  bool _analyzing = false;
  int _mode = 0; // 0 = scan motif, 1 = scan skintone
  CameraDevice _cam = CameraDevice.rear;

  bool _picking = false;
  static ({String owner, String reason, DateTime until})? _pause;

  Future<bool> _confirm(ScanKind kind, String provider) async {
    final skin = kind == ScanKind.skintone;
    final service = provider == 'gemini' ? 'Google Gemini' : 'OpenAI';
    return await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(skin ? 'Analisis warna kulit' : 'Kenali motif Tapis'),
            content: SingleChildScrollView(
              child: Text(
                '${skin ? "Gunakan foto area kulit saja, misalnya lengan, tanpa wajah." : "Gunakan foto kain tanpa wajah atau data pribadi."}\n\n'
                'Foto akan dikirim ke $service melalui KaiNara. Kebijakan pemrosesan dan penyimpanan penyedia berlaku. '
                'KaiNara hanya menyimpan ringkasan hasil di riwayat akun. Admin dapat mengakses riwayat tersebut.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(skin ? 'Setuju, tanpa wajah' : 'Setuju dan pindai'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _pick(ImageSource source) async {
    if (_picking) return;
    _picking = true;
    final kind = _mode == 0 ? ScanKind.motif : ScanKind.skintone;
    final api = ScanApi();
    String? scanOwner;
    try {
      final client = Supabase.instance.client;
      final owner = client.auth.currentUser?.id;
      scanOwner = owner;
      if (owner == null) throw const ScanFailure('Silakan masuk kembali.');
      final pause = _pause;
      if (pause != null && pause.owner == owner) {
        final remaining = pause.until.difference(DateTime.now()).inMilliseconds;
        if (remaining > 0) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  ScanLimit(pause.reason, (remaining / 1000).ceil()).message,
                ),
              ),
            );
          return;
        }
      }
      bool current() => mounted && client.auth.currentUser?.id == owner;
      final maxSide = kind == ScanKind.motif ? 1600.0 : 1024.0;
      final file = await _picker.pickImage(
        source: source,
        preferredCameraDevice: _cam,
        maxWidth: maxSide,
        maxHeight: maxSide,
        requestFullMetadata: false,
        imageQuality: 85,
      );
      if (file == null || !current()) return;
      if (await file.length() > 5 * 1024 * 1024) {
        throw const ScanFailure('Pilih foto berukuran maksimal 5 MB.');
      }
      final bytes = await file.readAsBytes();
      if (!mounted || !current()) return;
      setState(() {
        _bytes = bytes;
        _analyzing = true;
      });
      final provider = await api.provider(kind);
      if (!current() || !await _confirm(kind, provider) || !current()) return;
      var result = await api.analyze(
        kind: kind,
        provider: provider,
        bytes: bytes,
        accessToken: client.auth.currentSession!.accessToken,
      );
      if (client.auth.currentUser?.id != owner) return;
      final history = ScanHistory(client);
      if (kind == ScanKind.skintone && mounted) {
        List<SkinChoice> options;
        try {
          options = await history.palette();
        } catch (_) {
          options = const [];
        }
        if (client.auth.currentUser?.id != owner) return;
        if (mounted && options.isNotEmpty) {
          final choice = await showDialog<SkinChoice>(
            context: context,
            builder: (_) =>
                SkinChoiceDialog(options: options, estimate: result.name),
          );
          if (client.auth.currentUser?.id != owner) return;
          if (choice != null) result = result.confirmSkin(choice);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Palet tidak tersedia. Hasil hanya disimpan di riwayat.',
              ),
            ),
          );
        }
      }
      while (true) {
        try {
          await history.save(owner, result);
          break;
        } catch (_) {
          if (!mounted || !current()) return;
          final retry = await showDialog<bool>(
            context: context,
            builder: (dialog) => AlertDialog(
              title: const Text('Riwayat belum tersimpan'),
              content: const Text(
                'Coba simpan lagi tanpa mengirim ulang foto.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog, false),
                  child: const Text('Lihat hasil saja'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialog, true),
                  child: const Text('Coba simpan lagi'),
                ),
              ],
            ),
          );
          if (!mounted || !current()) return;
          if (retry != true) {
            await showScanSummary(context, result);
            return;
          }
        }
      }
      bool? profileSaved;
      if (result.skinId != null && current()) {
        try {
          await SkinProfile(client).save(owner, result.skinId!);
          profileSaved = true;
        } catch (_) {
          profileSaved = false;
        }
      }
      if (mounted && current()) {
        await showScanSummary(
          context,
          result,
          justSaved: true,
          profileSaved: profileSaved,
        );
      }
    } on ScanLimit catch (limit) {
      final owner = Supabase.instance.client.auth.currentUser?.id;
      if (owner == null || owner != scanOwner) return;
      if (limit.seconds != null) {
        _pause = (
          owner: owner,
          reason: limit.reason,
          until: DateTime.now().add(Duration(seconds: limit.seconds!)),
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 8),
              content: Text(limit.message),
            ),
          );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(switch (error) {
              ScanFailure() => error.message,
              TimeoutException() =>
                'Waktu tunggu habis. Periksa koneksi lalu coba lagi.',
              FormatException() => 'Respons layanan scan tidak dapat dibaca.',
              _ =>
                'Pemindaian gagal. Periksa izin kamera dan koneksi internet.',
            }),
          ),
        );
      }
    } finally {
      api.close();
      _picking = false;
      if (mounted) {
        setState(() {
          _analyzing = false;
          _bytes = null;
        });
      }
    }
  }

  void _showHelp() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.page,
        title: Text(
          'Cara memindai',
          style: AppText.serif(20, color: AppColors.maroon),
        ),
        content: Text(
          _mode == 0
              ? 'Arahkan kamera ke kain tapis hingga motif memenuhi bingkai, lalu tekan tombol pindai.'
              : 'Foto area lengan tanpa wajah di tempat terang untuk memperkirakan warna kulit.',
          style: AppText.sans(12, color: AppColors.dark, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Tutup',
              style: AppText.serif(16, color: AppColors.maroon),
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallButton(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x1A000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Icon(icon, size: 22, color: AppColors.maroon),
        ),
      ),
    );
  }

  Widget _shutter() {
    return GestureDetector(
      onTap: () => _pick(ImageSource.camera),
      child: Container(
        width: 76,
        height: 76,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Center(
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: AppColors.maroon,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.gold, width: 2),
            ),
            child: const Icon(
              Icons.center_focus_strong_outlined,
              color: Colors.white,
              size: 30,
            ),
          ),
        ),
      ),
    );
  }

  Widget _viewport() {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: AppColors.maroon,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000000)
                .withValues(alpha: _analyzing ? 0.28 : 0.08),
            blurRadius: _analyzing ? 18 : 6,
            offset: Offset(0, _analyzing ? 10 : 2),
          ),
        ],
      ),
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _bytes == null
                  ? _mode == 0
                        ? const AssetImg('assets/images/motif/motif_4.png')
                        : const ColoredBox(
                            color: AppColors.cream,
                            child: Center(
                              child: Padding(
                                padding: EdgeInsets.all(25),
                                child: Text(
                                  'Foto area lengan tanpa wajah',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: AppColors.maroon),
                                ),
                              ),
                            ),
                          )
                  : Image.memory(
                      _bytes!,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) =>
                          const Center(child: Text('Foto tidak dapat dibuka')),
                    ),
              if (_analyzing) const ColoredBox(color: Color(0x73000000)),
              Positioned.fill(child: CustomPaint(painter: _CornerPainter())),
              if (_analyzing)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC6B0D0D),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Text(
                      _mode == 0 ? 'ANALISIS MOTIF...' : 'ANALISIS SKINTONE...',
                      style: AppText.serif(15, weight: FontWeight.w700),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeToggle() {
    Widget seg(int i, String label) {
      final active = _mode == i;
      return Expanded(
        child: GestureDetector(
          onTap: _picking ? null : () => setState(() => _mode = i),
          child: Container(
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? AppColors.maroon : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              label,
              style: AppText.serif(
                14,
                color: active ? Colors.white : const Color(0xFF9A8F84),
                weight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFE6DDCF),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(children: [seg(0, 'scan motif'), seg(1, 'scan skintone')]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.page,
        body: Column(
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(20, mq.padding.top + 12, 20, 10),
              decoration: const BoxDecoration(
                color: AppColors.page,
                border: Border(bottom: BorderSide(color: Color(0xFFF1E8DE))),
              ),
              child: Row(
                children: [
                  Material(
                    color: AppColors.maroon,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () =>
                          context.canPop() ? context.pop() : context.go('/'),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.chevron_left,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      _mode == 0
                          ? 'PEMINDAI MOTIF TAPIS'
                          : 'PEMINDAI WARNA KULIT',
                      style: AppText.serif(
                        14,
                        color: AppColors.maroon,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _showHelp,
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Center(
                          child: Text(
                            '?',
                            style: AppText.serif(20, color: AppColors.maroon),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final height = constraints.maxHeight;
                  final frameSize = math.min(
                    constraints.maxWidth - 64,
                    height * 0.445,
                  );
                  final topSpacing = (height * 0.115).clamp(32.0, 88.0);
                  final controlSpacing = (height * 0.05).clamp(16.0, 36.0);
                  final modeSpacing = (height * 0.12).clamp(36.0, 88.0);
                  final bottomSpacing = (height * 0.10).clamp(28.0, 74.0);
                  final controlsWidth = math.min(
                    constraints.maxWidth * 0.63,
                    250.0,
                  );

                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    padding: EdgeInsets.only(bottom: mq.padding.bottom),
                    child: Column(
                      children: [
                        SizedBox(height: topSpacing),
                        SizedBox(
                          width: frameSize,
                          height: frameSize,
                          child: _viewport(),
                        ),
                        SizedBox(height: controlSpacing),
                        SizedBox(
                          width: controlsWidth,
                          height: 76,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _smallButton(
                                Icons.photo_library_outlined,
                                () => _pick(ImageSource.gallery),
                              ),
                              _shutter(),
                              _smallButton(
                                Icons.flip_camera_android_outlined,
                                () {
                                  setState(
                                    () => _cam = _cam == CameraDevice.rear
                                        ? CameraDevice.front
                                        : CameraDevice.rear,
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      duration: const Duration(seconds: 1),
                                      content: Text(
                                        _cam == CameraDevice.rear
                                            ? 'Kamera belakang'
                                            : 'Kamera depan',
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: modeSpacing),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _modeToggle(),
                        ),
                        SizedBox(height: bottomSpacing),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Empat sudut putih pada bingkai pindai.
class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.square;
    const m = 12.0, l = 28.0;
    final w = size.width, h = size.height;

    void corner(double x, double y, double dx, double dy) {
      canvas.drawLine(Offset(x, y), Offset(x + dx * l, y), p);
      canvas.drawLine(Offset(x, y), Offset(x, y + dy * l), p);
    }

    corner(m, m, 1, 1);
    corner(w - m, m, -1, 1);
    corner(m, h - m, 1, -1);
    corner(w - m, h - m, -1, -1);
  }

  @override
  bool shouldRepaint(covariant _CornerPainter old) => false;
}
