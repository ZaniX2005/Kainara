import 'package:material_ui/material_ui.dart';

import '../models/scan_record.dart';
import '../theme/app_colors.dart';

class SkinChoiceDialog extends StatefulWidget {
  const SkinChoiceDialog({
    super.key,
    required this.options,
    required this.estimate,
  });
  final List<SkinChoice> options;
  final String estimate;
  @override
  State<SkinChoiceDialog> createState() => _SkinChoiceDialogState();
}

class _SkinChoiceDialogState extends State<SkinChoiceDialog> {
  SkinChoice? selected;
  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: AppColors.page,
    title: const Text('Konfirmasi warna kulit'),
    content: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Perkiraan AI: ${widget.estimate}',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.maroon,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Pilih warna yang paling sesuai. Pilihan terakhir disimpan di profil dan dihitung dalam statistik admin. Jika dilewati, hanya riwayat yang bertambah dan pilihan sebelumnya tetap berlaku.',
          ),
          const SizedBox(height: 12),
          for (final option in widget.options)
            ListTile(
              contentPadding: EdgeInsets.zero,
              selected: selected == option,
              selectedColor: AppColors.maroon,
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: Color(option.color),
              ),
              title: Text(option.name),
              trailing: Icon(
                selected == option
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
              ),
              onTap: () => setState(() => selected = option),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Lewati'),
      ),
      FilledButton(
        onPressed: selected == null
            ? null
            : () => Navigator.pop(context, selected),
        child: const Text('Simpan pilihan'),
      ),
    ],
  );
}
