import 'package:flutter/material.dart';

import '../services/search_history.dart';

class SearchHistoryChoice {
  const SearchHistoryChoice.repeat(SearchEntry this.entry);
  const SearchHistoryChoice.clear() : entry = null;

  final SearchEntry? entry;
}

class SearchHistoryDialog extends StatelessWidget {
  const SearchHistoryDialog({super.key, required this.entries});

  final List<SearchEntry> entries;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Recent searches'),
      content: entries.isEmpty
          ? const Text('No recent searches yet.')
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final entry in entries)
                    ListTile(
                      leading: const Icon(Icons.history),
                      title: Text(entry.label),
                      onTap: () => Navigator.pop(
                        context,
                        SearchHistoryChoice.repeat(entry),
                      ),
                    ),
                ],
              ),
            ),
      actions: [
        if (entries.isNotEmpty)
          TextButton(
            onPressed: () =>
                Navigator.pop(context, const SearchHistoryChoice.clear()),
            child: const Text('Clear history'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
