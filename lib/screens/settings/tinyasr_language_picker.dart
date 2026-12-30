import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../services/tinyasr/tinyasr_catalog.dart';
import 'tinyasr_section.dart';

/// Searchable list of TinyASR languages; pops with the chosen code.
class TinyAsrLanguagePicker extends ConsumerStatefulWidget {
  const TinyAsrLanguagePicker({super.key, required this.exclude});

  final List<String> exclude;

  @override
  ConsumerState<TinyAsrLanguagePicker> createState() =>
      _TinyAsrLanguagePickerState();
}

class _TinyAsrLanguagePickerState extends ConsumerState<TinyAsrLanguagePicker> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final store = ref.watch(tinyAsrModelStoreProvider);
    final query = _query.trim().toLowerCase();
    final matches = tinyAsrLanguages.entries
        .where((e) =>
            !widget.exclude.contains(e.key) &&
            (e.key.toLowerCase().startsWith(query) ||
                e.value.toLowerCase().contains(query)))
        .toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.addLanguage)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                hintText: l10n.searchLanguages,
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).padding.bottom + 16),
              itemCount: matches.length,
              itemBuilder: (context, index) {
                final MapEntry(key: code, value: name) = matches[index];
                return FutureBuilder<bool>(
                  key: ValueKey(code),
                  future: store.isInstalled(code),
                  builder: (context, snapshot) => ListTile(
                    title: Text(name),
                    subtitle: Text(snapshot.data == true
                        ? l10n.languageNoDownload
                        : l10n.languageDownloadSize(
                            (tinyAsrPackFor(code).size / 1e6)
                                .round()
                                .toString())),
                    onTap: () => Navigator.pop(context, code),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
