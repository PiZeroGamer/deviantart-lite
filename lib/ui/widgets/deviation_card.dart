import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../models/deviation.dart';
import '../../theme/app_theme.dart';

/// Compact, immersive One UI Watch card optimized for 450x450 circular AMOLED.
class DeviationCard extends StatelessWidget {
  final Deviation deviation;
  final bool isSaved;
  final VoidCallback onTap;
  final VoidCallback? onSaveTap;

  const DeviationCard({
    super.key,
    required this.deviation,
    required this.isSaved,
    required this.onTap,
    this.onSaveTap,
  });

  @override
  Widget build(BuildContext context) {
    final thumbUrl = deviation.watchThumbUrl;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: DaTheme.surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: AspectRatio(
            aspectRatio: 16 / 11,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (thumbUrl != null)
                  CachedNetworkImage(
                    imageUrl: thumbUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 380,
                    placeholder: (_, __) => const ColoredBox(
                      color: DaTheme.surfaceAlt,
                      child: Center(
                        child: SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            color: DaTheme.green,
                          ),
                        ),
                      ),
                    ),
                    errorWidget: (_, __, ___) => const ColoredBox(
                      color: DaTheme.surfaceAlt,
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 20,
                        color: DaTheme.textSecondary,
                      ),
                    ),
                  )
                else
                  const ColoredBox(
                    color: DaTheme.surfaceAlt,
                    child: Icon(
                      Icons.image_outlined,
                      size: 22,
                      color: DaTheme.textSecondary,
                    ),
                  ),
                // Subtle bottom scrim so title & artist sit cleanly over the artwork
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.center,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Color(0xD8000000),
                      ],
                    ),
                  ),
                ),
                if (deviation.isMature)
                  Positioned(
                    top: 6,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '18+',
                        style: TextStyle(
                          fontSize: 8.2,
                          fontWeight: FontWeight.w800,
                          color: DaTheme.danger,
                        ),
                      ),
                    ),
                  ),
                if (onSaveTap != null)
                  Positioned(
                    top: 5,
                    right: 5,
                    child: GestureDetector(
                      onTap: onSaveTap,
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.62),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isSaved
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 13.5,
                          color: isSaved ? DaTheme.greenBright : Colors.white,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 7,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        deviation.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              deviation.author.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.2,
                                color: Colors.white.withValues(alpha: 0.78),
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.star_rounded,
                            size: 9.5,
                            color: DaTheme.greenBright,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            formatCompactCount(deviation.stats.favourites),
                            style: const TextStyle(
                              fontSize: 9,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
