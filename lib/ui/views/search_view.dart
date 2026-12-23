import 'package:flutter/material.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/deviation_card.dart';
import '../widgets/watch_helpers.dart';
import 'deviation_detail_view.dart';

class SearchView extends StatefulWidget {
  final AppController controller;

  const SearchView({super.key, required this.controller});

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  static const _quickTags = [
    'digitalart',
    'cyberpunk',
    'landscape',
    'pixelart',
    'anime',
    'scifi',
    'conceptart',
    'fantasy',
  ];

  final TextEditingController _queryCtrl = TextEditingController();

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  void _runQuery(String q, {bool isTag = false}) {
    final trimmed = q.trim();
    if (trimmed.isEmpty) return;
    _queryCtrl.text = trimmed;
    FocusScope.of(context).unfocus();
    widget.controller.search(trimmed, isTag: isTag, refresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final results = ctrl.searchResults;

    return BezelScrollList(
      children: [
        WatchHeader(
          title: 'Keşfet',
          subtitle: ctrl.activeSearchQuery.isEmpty
              ? 'Etiket veya arama'
              : ctrl.activeSearchIsTag
                  ? '#${ctrl.activeSearchQuery}'
                  : ctrl.activeSearchQuery,
        ),
        TextField(
          controller: _queryCtrl,
          textInputAction: TextInputAction.search,
          onSubmitted: (val) => _runQuery(val, isTag: val.startsWith('#')),
          style: const TextStyle(fontSize: 11.5),
          decoration: InputDecoration(
            hintText: 'Ara veya #etiket...',
            suffixIcon: IconButton(
              iconSize: 16,
              onPressed: () => _runQuery(
                _queryCtrl.text,
                isTag: _queryCtrl.text.trim().startsWith('#'),
              ),
              icon: const Icon(Icons.search_rounded, color: DaTheme.green),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            for (final tag in _quickTags)
              ActionChip(
                label: Text('#$tag'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 0),
                backgroundColor: DaTheme.surfaceAlt,
                side: const BorderSide(color: DaTheme.border),
                shape: const StadiumBorder(),
                labelStyle: const TextStyle(
                  fontSize: 9.5,
                  color: DaTheme.textPrimary,
                ),
                onPressed: () => _runQuery(tag, isTag: true),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (ctrl.isSearching && results.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: DaTheme.green,
                ),
              ),
            ),
          )
        else if (ctrl.searchError != null && results.isEmpty)
          WatchEmptyState(
            icon: Icons.error_outline_rounded,
            message: ctrl.searchError!,
          )
        else if (results.isNotEmpty) ...[
          for (final dev in results)
            DeviationCard(
              deviation: dev,
              isSaved: ctrl.isSavedLocally(dev.deviationId),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DeviationDetailView(
                    controller: ctrl,
                    deviation: dev,
                  ),
                ),
              ),
              onSaveTap: () => ctrl.toggleSaveOrFave(dev),
            ),
          if (ctrl.searchHasMore)
            OutlinedButton(
              onPressed: ctrl.isSearching
                  ? null
                  : () => ctrl.search(
                        ctrl.activeSearchQuery,
                        isTag: ctrl.activeSearchIsTag,
                        refresh: false,
                      ),
              child: const Text('Daha Fazla'),
            ),
        ],
      ],
    );
  }
}
