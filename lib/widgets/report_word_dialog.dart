import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/word_pair.dart';
import '../models/word_report.dart';
import '../state/game_provider.dart';
import 'feedback_dialog.dart' show kDeveloperEmail;

/// "Kelimeyi şikayet et" diyaloğunu açar.
///
/// DİKKAT: Diyalog hem ana hem siyah kelimeyi gösterir. Bu yüzden SADECE
/// rollerin açıklandığı tur sonu ekranında ve kütüphane yönetiminde
/// kullanılmalıdır; tur sırasında asla.
Future<void> showReportWordDialog(BuildContext context, WordPair pair) {
  return showDialog<void>(
    context: context,
    builder: (_) => ReportWordDialog(pair: pair),
  );
}

class ReportWordDialog extends StatefulWidget {
  final WordPair pair;
  const ReportWordDialog({super.key, required this.pair});

  @override
  State<ReportWordDialog> createState() => _ReportWordDialogState();
}

class _ReportWordDialogState extends State<ReportWordDialog> {
  final _note = TextEditingController();
  String _reason = kReportReasons.first;
  bool _remove = true;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit({required bool sendMail}) async {
    final provider = context.read<GameProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final report = provider.reportWord(
      pair: widget.pair,
      reason: _reason,
      note: _note.text,
      removeFromLibrary: _remove,
    );
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(_remove
            ? 'Şikayet kaydedildi, çift kütüphaneden kaldırıldı. Teşekkürler!'
            : 'Şikayet kaydedildi. Teşekkürler!'),
      ),
    );
    if (sendMail) await _openMail(report, messenger);
  }

  Future<void> _openMail(WordReport report, ScaffoldMessengerState messenger) async {
    final uri = Uri(
      scheme: 'mailto',
      path: kDeveloperEmail,
      query: {
        'subject': 'Casus Kim? - Kelime şikayeti',
        'body': report.toMailBody(),
      }.entries.map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}').join('&'),
    );
    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched) {
      await Clipboard.setData(const ClipboardData(text: kDeveloperEmail));
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Mail uygulaması açılamadı. E-posta adresi panoya kopyalandı.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      backgroundColor: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Kelimeyi Şikayet Et',
        style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.secondary),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.pair.mainWord}  →  ${widget.pair.spyWord}',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final reason in kReportReasons)
                  ChoiceChip(
                    label: Text(reason),
                    selected: _reason == reason,
                    onSelected: (_) => setState(() => _reason = reason),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLines: 2,
              style: theme.textTheme.bodyLarge,
              decoration: InputDecoration(
                hintText: 'Not (isteğe bağlı)',
                filled: true,
                fillColor: theme.scaffoldBackgroundColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _remove,
              onChanged: (v) => setState(() => _remove = v ?? false),
              title: const Text('Bu çifti kütüphaneden kaldır'),
              subtitle: const Text('Bir daha karşına çıkmaz.'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('İptal', style: TextStyle(color: Colors.white60)),
        ),
        TextButton(
          onPressed: () => _submit(sendMail: false),
          child: const Text('Kaydet'),
        ),
        ElevatedButton(
          onPressed: () => _submit(sendMail: true),
          child: const Text('Kaydet + E-posta'),
        ),
      ],
    );
  }
}