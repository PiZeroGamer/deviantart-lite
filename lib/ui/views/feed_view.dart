import 'package:flutter/material.dart';
import '../../models/deviation.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/deviation_card.dart';
import '../widgets/watch_helpers.dart';
import 'deviation_detail_view.dart';

class FeedView extends StatelessWidget {
  final AppController controller;

  const FeedView({super.key, required this.controller});

  void _openDetail(BuildContext context, Deviation dev) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DeviationDetailView(
          controller: controller,
          deviation: dev,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = controller.feedItems;

    return RefreshIndicator(
      color: DaTheme.green,
      backgroundColor: DaTheme.surface,
      onRefresh: () => controller.loadFeed(refresh: true),
      child: BezelScrollList(
        children: [
          WatchHeader(
            title: 'DA Lite',
            subtitle: controller.activeFeed.label,
            showOnlineDot: controller.isConnected,
          ),
          _FeedFilterPills(
            active: controller.activeFeed,
            onSelect: controller.setFeed,
          ),
          const SizedBox(height: 8),
          if (controller.isLoadingFeed && items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: DaTheme.green,
                  ),
                ),
              ),
            )
          else if (controller.feedError != null && items.isEmpty)
            WatchEmptyState(
              icon: Icons.cloud_off_rounded,
              message: controller.feedError!,
              actionLabel: 'Tekrar Dene',
              onAction: () => controller.loadFeed(refresh: true),
            )
          else if (items.isEmpty)
            WatchEmptyState(
              icon: Icons.image_search_rounded,
              message: 'Bu akışta eser bulunamadı.',
              actionLabel: 'Yenile',
              onAction: () => controller.loadFeed(refresh: true),
            )
          else ...[
            for (final dev in items)
              DeviationCard(
                deviation: dev,
                isSaved: controller.isSavedLocally(dev.deviationId),
                onTap: () => _openDetail(context, dev),
                onSaveTap: () => controller.toggleSaveOrFave(dev),
              ),
            if (controller.hasMoreFeed)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Center(
                  child: OutlinedButton(
                    onPressed: controller.isLoadingMore
                        ? null
                        : () => controller.loadFeed(refresh: false),
                    child: controller.isLoadingMore
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: DaTheme.green,
                            ),
                          )
                        : const Text('Daha Fazla'),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _FeedFilterPills extends StatelessWidget {
  final FeedKind active;
  final ValueChanged<FeedKind> onSelect;

  const _FeedFilterPills({
    required this.active,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      children: [
        for (final kind in FeedKind.values)
          GestureDetector(
            onTap: () => onSelect(kind),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
              decoration: BoxDecoration(
                color: kind == active ? DaTheme.green : DaTheme.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                kind.label,
                style: TextStyle(
                  fontSize: 9.2,
                  fontWeight: FontWeight.w700,
                  color: kind == active ? Colors.black : DaTheme.textPrimary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
