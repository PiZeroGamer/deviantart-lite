import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../models/deviation.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import 'artist_gallery_view.dart';

class DeviationDetailView extends StatefulWidget {
  final AppController controller;
  final Deviation deviation;

  const DeviationDetailView({
    super.key,
    required this.controller,
    required this.deviation,
  });

  @override
  State<DeviationDetailView> createState() => _DeviationDetailViewState();
}

class _DeviationDetailViewState extends State<DeviationDetailView> {
  bool _showOverlay = true;
  DeviationMetadata? _metadata;
  bool _loadingMeta = false;

  @override
  void initState() {
    super.initState();
    _loadMetadata();
  }

  Future<void> _loadMetadata() async {
    setState(() => _loadingMeta = true);
    try {
      final meta = await widget.controller.api
          .getDeviationMetadata(widget.deviation.deviationId);
      if (mounted) setState(() => _metadata = meta);
    } catch (_) {
      // Metadata is optional on small watch view.
    } finally {
      if (mounted) setState(() => _loadingMeta = false);
    }
  }

  void _openArtistGallery() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ArtistGalleryView(
          controller: widget.controller,
          username: widget.deviation.author.username,
        ),
      ),
    );
  }

  void _showInfoSheet() {
    final dev = widget.deviation;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: DaTheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Center(
              child: Container(
                width: 28,
                height: 3,
                decoration: BoxDecoration(
                  color: DaTheme.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              dev.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _openArtistGallery();
              },
              child: Text(
                '@${dev.author.username}',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: DaTheme.greenBright,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.star_rounded, size: 12, color: DaTheme.green),
                const SizedBox(width: 3),
                Text(
                  formatCompactCount(dev.stats.favourites),
                  style: const TextStyle(fontSize: 10.5),
                ),
                const SizedBox(width: 12),
                const Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 11,
                  color: DaTheme.textSecondary,
                ),
                const SizedBox(width: 3),
                Text(
                  formatCompactCount(dev.stats.comments),
                  style: const TextStyle(fontSize: 10.5),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_loadingMeta)
              const Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: DaTheme.green,
                  ),
                ),
              )
            else if ((_metadata?.description ?? '').isNotEmpty)
              Text(
                _metadata!.description,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: DaTheme.textSecondary,
                ),
              ),
            if ((_metadata?.tags ?? const []).isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: [
                  for (final tag in _metadata!.tags.take(10))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: DaTheme.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: DaTheme.border, width: 0.6),
                      ),
                      child: Text(
                        '#$tag',
                        style: const TextStyle(
                          fontSize: 9.2,
                          color: DaTheme.textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dev = widget.deviation;
    final imgUrl = dev.fullPreviewUrl;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isSaved = widget.controller.isSavedLocally(dev.deviationId);

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                onTap: () => setState(() => _showOverlay = !_showOverlay),
                child: imgUrl == null
                    ? const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: DaTheme.textSecondary,
                        ),
                      )
                    : InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 4.0,
                        child: Center(
                          child: CachedNetworkImage(
                            imageUrl: imgUrl,
                            fit: BoxFit.contain,
                            placeholder: (_, __) => const Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: DaTheme.green,
                              ),
                            ),
                            errorWidget: (_, __, ___) => const Icon(
                              Icons.broken_image_outlined,
                              color: DaTheme.textSecondary,
                            ),
                          ),
                        ),
                      ),
              ),
              if (_showOverlay) ...[
                // Top scrim with back button
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.8),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        ),
                        Expanded(
                          child: Text(
                            dev.title,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: _showInfoSheet,
                          icon: const Icon(Icons.info_outline_rounded, size: 17),
                        ),
                      ],
                    ),
                  ),
                ),
                // Bottom action pills
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.86),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          style: IconButton.styleFrom(
                            backgroundColor: DaTheme.surfaceAlt,
                            foregroundColor: isSaved
                                ? DaTheme.greenBright
                                : Colors.white,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () =>
                              widget.controller.toggleSaveOrFave(dev),
                          icon: Icon(
                            isSaved
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: ActionChip(
                            avatar: const Icon(
                              Icons.person_rounded,
                              size: 13,
                              color: DaTheme.greenBright,
                            ),
                            label: Text(
                              dev.author.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            backgroundColor: DaTheme.surfaceAlt,
                            side: const BorderSide(
                              color: DaTheme.border,
                              width: 0.7,
                            ),
                            shape: const StadiumBorder(),
                            labelStyle: const TextStyle(
                              fontSize: 10,
                              color: DaTheme.textPrimary,
                            ),
                            onPressed: _openArtistGallery,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
