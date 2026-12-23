import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../models/deviation.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/deviation_card.dart';
import '../widgets/watch_helpers.dart';
import 'deviation_detail_view.dart';

class ArtistGalleryView extends StatefulWidget {
  final AppController controller;
  final String username;

  const ArtistGalleryView({
    super.key,
    required this.controller,
    required this.username,
  });

  @override
  State<ArtistGalleryView> createState() => _ArtistGalleryViewState();
}

class _ArtistGalleryViewState extends State<ArtistGalleryView> {
  DeviantUserProfile? _profile;
  List<Deviation> _gallery = const [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _nextOffset = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(refresh: true);
  }

  Future<void> _load({bool refresh = false}) async {
    if (refresh) {
      setState(() {
        _loading = true;
        _error = null;
        _nextOffset = 0;
      });
    } else {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    }

    try {
      if (refresh) {
        try {
          _profile = await widget.controller.api.getUserProfile(widget.username);
        } catch (_) {}
      }
      final page = await widget.controller.api.getUserGallery(
        username: widget.username,
        offset: refresh ? 0 : _nextOffset,
        limit: 12,
        matureContent: widget.controller.matureContent,
      );
      final withImages = page.results.where((d) => d.hasImage).toList();
      if (mounted) {
        setState(() {
          _gallery = refresh ? withImages : [..._gallery, ...withImages];
          _hasMore = page.hasMore;
          _nextOffset = page.nextOffset ?? _gallery.length;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;

    return Scaffold(
      backgroundColor: DaTheme.bg,
      body: BezelScrollList(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded, size: 17),
              ),
              if ((_profile?.userIcon ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: CircleAvatar(
                    radius: 12,
                    backgroundColor: DaTheme.surfaceAlt,
                    backgroundImage:
                        CachedNetworkImageProvider(_profile!.userIcon),
                  ),
                ),
              Flexible(
                child: Text(
                  widget.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (_profile != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${formatCompactCount(_profile!.deviations)} eser · ${formatCompactCount(_profile!.watchers)} takipçi',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 9.8,
                  color: DaTheme.textSecondary,
                ),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: DaTheme.green,
                ),
              ),
            )
          else if (_error != null && _gallery.isEmpty)
            WatchEmptyState(
              icon: Icons.error_outline_rounded,
              message: _error!,
              actionLabel: 'Tekrar Dene',
              onAction: () => _load(refresh: true),
            )
          else if (_gallery.isEmpty)
            const WatchEmptyState(
              icon: Icons.collections_outlined,
              message: 'Galeride eser yok.',
            )
          else ...[
            for (final dev in _gallery)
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
            if (_hasMore)
              OutlinedButton(
                onPressed: _loadingMore ? null : () => _load(refresh: false),
                child: _loadingMore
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
          ],
        ],
      ),
    );
  }
}
