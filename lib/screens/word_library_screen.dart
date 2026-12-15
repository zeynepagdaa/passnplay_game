import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/word_pair.dart';
import '../state/game_provider.dart';
import '../widgets/report_word_dialog.dart';

/// TEK kelime kütüphanesini yönetir: ara, ekle, düzenle (sil + yenisini ekle),
/// sil (geri al ile), tekrarları temizle, varsayılana sıfırla ve şikayet et.
class WordLibraryScreen extends StatefulWidget {
  const WordLibraryScreen({super.key});

  @override
  State<WordLibraryScreen> createState() => _WordLibraryScreenState();
}

class _WordLibraryScreenState extends State<WordLibraryScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final theme = Theme.of(context);
    final all = provider.libraryPairs;
    final q = normalizeTr(_query);
    final pairs = q.isEmpty
        ? all
        : all
            .where((p) =>
                normalizeTr(p.mainWord).contains(q) || normalizeTr(p.spyWord).contains(q))
            .toList();
    final lib = provider.library;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelime Kütüphanesi'),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: theme.colorScheme.primary),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            tooltip: 'Kelime çifti ekle',
            icon: Icon(Icons.add_circle_outline_rounded, color: theme.colorScheme.primary),
            onPressed: () => _showEditor(
              context,
              title: 'KELİME ÇİFTİ EKLE',
              onSubmit: (main, spy) => provider.addLibraryPair(main, spy),
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'dupes') _cleanDuplicates(context);
              if (value == 'reset') _confirmReset(context);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'dupes', child: Text('Tekrarları temizle')),
              PopupMenuItem(value: 'reset', child: Text('Varsayılana sıfırla')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Column(
            children: [
              Text(
                '${all.length} çift • ${lib.userPairCount} eklenen • ${lib.removedBuiltinCount} silinen',
                style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white54),
              ),
              const SizedBox(height: 10),
              TextField(
                style: theme.textTheme.bodyLarge,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Kelime ara...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: theme.colorScheme.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: pairs.isEmpty
                    ? Center(
                        child: Text(
                          all.isEmpty
                              ? 'Kütüphane boş. Sağ üstteki + ile çift ekleyin.'
                              : 'Sonuç bulunamadı.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                      )
                    : ListView.separated(
                        itemCount: pairs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) => _PairTile(
                          pair: pairs[i],
                          onEdit: () => _showEditor(
                            context,
                            title: 'ÇİFTİ DÜZENLE',
                            initialMain: pairs[i].mainWord,
                            initialSpy: pairs[i].spyWord,
                            onSubmit: (main, spy) =>
                                provider.replaceLibraryPair(pairs[i].id, main, spy),
                          ),
                          onDelete: () => _delete(context, pairs[i]),
                          onReport: () => showReportWordDialog(context, pairs[i]),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _delete(BuildContext context, WordPair pair) {
    final provider = context.read<GameProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final removed = provider.removeLibraryPair(pair.id);
    if (removed == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('"${removed.mainWord} → ${removed.spyWord}" silindi'),
        action: SnackBarAction(
          label: 'GERİ AL',
          onPressed: () => provider.restoreLibraryPair(removed),
        ),
      ),
    );
  }

  Future<void> _cleanDuplicates(BuildContext context) async {
    final provider = context.read<GameProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final dups = provider.findLibraryDuplicates();
    if (dups.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Tekrar eden çift bulunamadı.')));
      return;
    }
    final preview = dups
        .take(8)
        .map((d) => '• ${d.remove.mainWord} → ${d.remove.spyWord}  (${d.reason}; kalan: ${d.keep.mainWord} → ${d.keep.spyWord})')
        .join('\n');
    final more = dups.length > 8 ? '\n… ve ${dups.length - 8} tane daha' : '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${dups.length} tekrar bulundu'),
        content: SingleChildScrollView(
          child: Text('Her tekrar grubundan biri kalır, diğerleri silinir:\n\n$preview$more'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tekrarları sil')),
        ],
      ),
    );
    if (ok != true) return;
    final removed = provider.removeLibraryDuplicates();
    messenger.showSnackBar(SnackBar(content: Text('$removed tekrar eden çift silindi.')));
  }

  Future<void> _confirmReset(BuildContext context) async {
    final provider = context.read<GameProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Varsayılana sıfırla?'),
        content: const Text(
          'Sildiğiniz dahili çiftler geri gelir, eklediğiniz ve düzenlediğiniz çiftler silinir.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sıfırla')),
        ],
      ),
    );
    if (ok != true) return;
    provider.resetLibrary();
    messenger.showSnackBar(const SnackBar(content: Text('Kütüphane varsayılana döndü.')));
  }

  void _showEditor(
    BuildContext context, {
    required String title,
    String initialMain = '',
    String initialSpy = '',
    required String? Function(String main, String spy) onSubmit,
  }) {
    showDialog<void>(
      context: context,
      builder: (_) => _PairEditorDialog(
        title: title,
        initialMain: initialMain,
        initialSpy: initialSpy,
        onSubmit: onSubmit,
      ),
    );
  }
}

class _PairTile extends StatelessWidget {
  final WordPair pair;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onReport;

  const _PairTile({
    required this.pair,
    required this.onEdit,
    required this.onDelete,
    required this.onReport,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.only(left: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: pair.isBuiltin
              ? Colors.white10
              : theme.colorScheme.tertiary.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              pair.mainWord,
              style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
          const Icon(Icons.arrow_forward_rounded, size: 14, color: Colors.white38),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              pair.spyWord,
              style: TextStyle(fontWeight: FontWeight.w600, color: theme.colorScheme.secondary),
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white54),
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
              if (value == 'report') onReport();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Düzenle')),
              PopupMenuItem(value: 'delete', child: Text('Sil')),
              PopupMenuItem(value: 'report', child: Text('Şikayet et')),
            ],
          ),
        ],
      ),
    );
  }
}

class _PairEditorDialog extends StatefulWidget {
  final String title;
  final String initialMain;
  final String initialSpy;
  final String? Function(String main, String spy) onSubmit;

  const _PairEditorDialog({
    required this.title,
    required this.initialMain,
    required this.initialSpy,
    required this.onSubmit,
  });

  @override
  State<_PairEditorDialog> createState() => _PairEditorDialogState();
}

class _PairEditorDialogState extends State<_PairEditorDialog> {
  late final TextEditingController _main = TextEditingController(text: widget.initialMain);
  late final TextEditingController _spy = TextEditingController(text: widget.initialSpy);
  String? _error;

  @override
  void dispose() {
    _main.dispose();
    _spy.dispose();
    super.dispose();
  }

  void _submit() {
    final error = widget.onSubmit(_main.text, _spy.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop();
  }

  InputDecoration _decoration(ThemeData theme, String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: theme.scaffoldBackgroundColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      backgroundColor: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        widget.title,
        style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.tertiary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _main,
            autofocus: true,
            textInputAction: TextInputAction.next,
            style: theme.textTheme.bodyLarge,
            onChanged: (_) => setState(() => _error = null),
            decoration: _decoration(theme, 'Ana kelime (masumlar)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _spy,
            textInputAction: TextInputAction.done,
            style: theme.textTheme.bodyLarge,
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _submit(),
            decoration: _decoration(theme, 'Siyah kelime (çağrışımlı casus)'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: theme.colorScheme.secondary, fontSize: 14)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('İptal', style: TextStyle(color: Colors.white60)),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Kaydet')),
      ],
    );
  }
}