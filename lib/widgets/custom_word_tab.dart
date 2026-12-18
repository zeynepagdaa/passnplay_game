import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/word_pair.dart';
import '../models/word_report.dart';
import '../state/game_provider.dart';
import 'word_tag_chip.dart';

/// Sol çekmecedeki (RulesDrawer) 3. sekme:
/// Üstte "Standart paket" bilgisi, altında "Eklediklerim" ve
/// "Şikayet Edilenler" alt sekmeleri bulunur.
class CustomWordsTab extends StatefulWidget {
  const CustomWordsTab({super.key});

  @override
  State<CustomWordsTab> createState() => _CustomWordsTabState();
}

class _CustomWordsTabState extends State<CustomWordsTab> {
  WordPair? _lastRemoved;
  String? _statusMessage;
  bool _statusIsError = false;

  void _openEditor(
    BuildContext context, {
    required String title,
    String initialMain = '',
    String initialSpy = '',
    String initialTag = defaultWordTag,
    required String? Function(String main, String spy, String tag) onSubmit,
  }) {
    showDialog<void>(
      context: context,
      builder: (_) => _CustomPairDialog(
        title: title,
        initialMain: initialMain,
        initialSpy: initialSpy,
        initialTag: initialTag,
        onSubmit: onSubmit,
      ),
    );
  }

  void _deletePair(GameProvider provider, WordPair pair) {
    final removed = provider.removeLibraryPair(pair.id);
    if (removed == null || !mounted) return;
    setState(() {
      _lastRemoved = removed;
      _statusMessage = null;
    });
  }

  void _undoDelete(GameProvider provider) {
    final pair = _lastRemoved;
    if (pair == null) return;
    provider.restoreLibraryPair(pair);
    setState(() => _lastRemoved = null);
  }

  void _restoreReport(GameProvider provider, WordReport report) {
    final error = provider.restoreReportedWord(report);
    if (!mounted) return;
    setState(() {
      _statusMessage = error ?? '"${report.mainWord} → ${report.spyWord}" geri eklendi.';
      _statusIsError = error != null;
    });
  }

  Future<void> _confirmRestoreHidden(
    BuildContext context,
    GameProvider provider,
    int count,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çıkarılanları geri getir?'),
        content: Text(
          'Şikayet edilip paketten çıkarılan $count kelime standart pakete geri eklenecek. '
          'Kendi eklediğin kelimeler korunur.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Geri getir'),
          ),
        ],
      ),
    );
    if (ok == true) {
      provider.restoreHiddenBuiltinPairs();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final theme = Theme.of(context);
    final customPairs =
        provider.libraryPairs.where((p) => !p.isBuiltin).toList(growable: false);
    final reports = provider.wordReports;
    final hiddenCount = provider.library.removedBuiltinCount;

    return DefaultTabController(
      length: 2,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Standart paket',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                        if (hiddenCount > 0) ...[
                          const SizedBox(height: 2),
                          Text(
                            '$hiddenCount kelime çıkarıldı',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white54,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (hiddenCount > 0)
                    IconButton(
                      tooltip: 'Çıkarılanları geri getir',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.restore_rounded, size: 19),
                      color: Colors.white70,
                      onPressed: () =>
                          _confirmRestoreHidden(context, provider, hiddenCount),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              height: 36,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A24),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.45),
                  ),
                ),
                labelColor: theme.colorScheme.primary,
                unselectedLabelColor: Colors.white60,
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                labelStyle: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
                tabs: const [
                  Tab(text: 'Eklediklerim'),
                  Tab(text: 'Şikayet Edilenler'),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: TabBarView(
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildCustomWordsView(context, theme, provider, customPairs),
                  _buildReportsView(theme, provider, reports),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomWordsView(
    BuildContext context,
    ThemeData theme,
    GameProvider provider,
    List<WordPair> customPairs,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              foregroundColor: theme.colorScheme.primary,
            ),
            icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
            label: const Text(
              'Kelime ekle',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            onPressed: () => _openEditor(
              context,
              title: 'KELİME ÇİFTİ EKLE',
              onSubmit: (main, spy, tag) =>
                  provider.addLibraryPair(main, spy, tag: tag),
            ),
          ),
        ),
        Expanded(
          child: customPairs.isEmpty
              ? const Center(
                  child: Text(
                    'Henüz kendi kelimeni eklemedin.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.white54),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(top: 2, bottom: 8),
                  itemCount: customPairs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final pair = customPairs[i];
                    return _CustomPairTile(
                      pair: pair,
                      onEdit: () => _openEditor(
                        context,
                        title: 'ÇİFTİ DÜZENLE',
                        initialMain: pair.mainWord,
                        initialSpy: pair.spyWord,
                        initialTag: pair.tag,
                        onSubmit: (main, spy, tag) => provider
                            .replaceLibraryPair(pair.id, main, spy, tag: tag),
                      ),
                      onDelete: () => _deletePair(provider, pair),
                    );
                  },
                ),
        ),
        if (_lastRemoved != null) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A24),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '"${_lastRemoved!.mainWord}" silindi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => _undoDelete(provider),
                  child: const Text('GERİ AL'),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  color: Colors.white38,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => _lastRemoved = null),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReportsView(
    ThemeData theme,
    GameProvider provider,
    List<WordReport> reports,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: reports.isEmpty
              ? const Center(
                  child: Text(
                    'Şikayet edilen kelime yok.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.white54),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  itemCount: reports.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final report = reports[i];
                    return _ReportedWordTile(
                      report: report,
                      onRestore: report.removedFromLibrary
                          ? () => _restoreReport(provider, report)
                          : null,
                    );
                  },
                ),
        ),
        if (_statusMessage != null) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A24),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _statusIsError
                    ? theme.colorScheme.error.withValues(alpha: 0.5)
                    : Colors.white12,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _statusMessage!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: _statusIsError
                          ? theme.colorScheme.error
                          : Colors.white70,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  color: Colors.white38,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => _statusMessage = null),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _CustomPairTile extends StatelessWidget {
  final WordPair pair;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _CustomPairTile({
    required this.pair,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 2, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.tertiary.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${pair.mainWord} → ${pair.spyWord}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                WordTagChip(tag: pair.tag),
              ],
            ),
          ),
          PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.more_vert_rounded,
              size: 18,
              color: Colors.white54,
            ),
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Düzenle')),
              PopupMenuItem(value: 'delete', child: Text('Sil')),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReportedWordTile extends StatelessWidget {
  final WordReport report;
  final VoidCallback? onRestore;

  const _ReportedWordTile({
    required this.report,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: report.removedFromLibrary
              ? theme.colorScheme.secondary.withValues(alpha: 0.4)
              : Colors.white12,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${report.mainWord} → ${report.spyWord}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                const SizedBox(height: 4),
                WordTagChip(tag: report.tag),
                Text(
                  report.reason,
                  style: const TextStyle(fontSize: 11, color: Colors.white60),
                ),
                if (report.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    report.note.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.white38),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (onRestore != null)
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                foregroundColor: theme.colorScheme.primary,
              ),
              onPressed: onRestore,
              child: const Text(
                'Geri al',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.only(top: 6, right: 4),
              child: Text(
                'Pakette',
                style: TextStyle(fontSize: 11, color: Colors.white38),
              ),
            ),
        ],
      ),
    );
  }
}

class _CustomPairDialog extends StatefulWidget {
  final String title;
  final String initialMain;
  final String initialSpy;
  final String initialTag;
  final String? Function(String main, String spy, String tag) onSubmit;

  const _CustomPairDialog({
    required this.title,
    required this.initialMain,
    required this.initialSpy,
    required this.initialTag,
    required this.onSubmit,
  });

  @override
  State<_CustomPairDialog> createState() => _CustomPairDialogState();
}

class _CustomPairDialogState extends State<_CustomPairDialog> {
  late final TextEditingController _main =
      TextEditingController(text: widget.initialMain);
  late final TextEditingController _spy =
      TextEditingController(text: widget.initialSpy);
  late String _tag = normalizeTag(widget.initialTag);
  String? _error;

  @override
  void dispose() {
    _main.dispose();
    _spy.dispose();
    super.dispose();
  }

  void _submit() {
    final error = widget.onSubmit(_main.text, _spy.text, _tag);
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
        style: theme.textTheme.titleLarge
            ?.copyWith(color: theme.colorScheme.tertiary),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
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
              decoration: _decoration(theme, 'Siyah kelime (casus)'),
            ),
            const SizedBox(height: 12),
            const Text(
              'Etiket',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white60,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: WordTagStyle.availableTags.map((tagKey) {
                final style = WordTagStyle.resolve(tagKey);
                final selected = _tag == tagKey;
                return ChoiceChip(
                  showCheckmark: false,
                  label: Text(style.label),
                  selected: selected,
                  selectedColor: style.color.withValues(alpha: 0.25),
                  backgroundColor: theme.scaffoldBackgroundColor,
                  side: BorderSide(
                    color: selected ? style.color : Colors.white24,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? style.color : Colors.white70,
                  ),
                  onSelected: (_) => setState(() {
                    _tag = tagKey;
                    _error = null;
                  }),
                );
              }).toList(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(
                  color: theme.colorScheme.secondary,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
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