import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

const String kDeveloperEmail = 'zeynepagda07@gmail.com';

class FeedbackDialog extends StatefulWidget {
  const FeedbackDialog({super.key});

  @override
  State<FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<FeedbackDialog> {
  final _controller = TextEditingController();
  String _category = 'Öneri';
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _sendFeedback() async {
    final message = _controller.text.trim();
    if (message.isEmpty) {
      setState(() => _errorText = 'Lütfen bir mesaj yazın.');
      return;
    }

    final uri = Uri(
      scheme: 'mailto',
      path: kDeveloperEmail,
      query: _encodeQueryParameters({
        'subject': 'Casus Kim? - $_category',
        'body': message,
      }),
    );

    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }

    if (!mounted) return;

    if (launched) {
      Navigator.of(context).pop();
    } else {
      await Clipboard.setData(const ClipboardData(text: kDeveloperEmail));
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Mail uygulaması açılamadı. E-posta adresi panoya kopyalandı: $kDeveloperEmail',
          ),
          backgroundColor: Theme.of(context).colorScheme.secondary,
        ),
      );
    }
  }

  String _encodeQueryParameters(Map<String, String> params) {
    return params.entries
        .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
        .join('&');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      backgroundColor: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Geri Bildirim Gönder',
        style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.primary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'Öneri', label: Text('Öneri')),
              ButtonSegment(value: 'Hata', label: Text('Hata')),
              ButtonSegment(value: 'Kelime', label: Text('Kelime')),
            ],
            selected: {_category},
            onSelectionChanged: (val) => setState(() => _category = val.first),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            maxLines: 4,
            style: theme.textTheme.bodyLarge,
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
            decoration: InputDecoration(
              hintText: 'Görüşünü veya bulduğun hatayı yaz...',
              errorText: _errorText,
              filled: true,
              fillColor: theme.scaffoldBackgroundColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('İptal', style: TextStyle(color: Colors.white60)),
        ),
        ElevatedButton(
          onPressed: _sendFeedback,
          child: const Text('Mail ile Gönder'),
        ),
      ],
    );
  }
}