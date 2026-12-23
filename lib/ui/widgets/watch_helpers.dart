import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// Safe insets helper tuned for Samsung Galaxy Watch 4 Classic (450x450 / 340dpi ≈ 212dp).
class WatchLayout {
  final Size size;
  final bool isRound;

  const WatchLayout({required this.size, required this.isRound});

  factory WatchLayout.of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final aspect = size.height == 0 ? 1.0 : size.width / size.height;
    final isRound = (aspect - 1.0).abs() < 0.14 && size.shortestSide <= 480;
    return WatchLayout(size: size, isRound: isRound);
  }

  /// Side inset keeping cards/pills centered inside the circular bezel.
  double get horizontalPadding => isRound ? size.width * 0.105 : 10.0;

  /// Top inset so the first item clears the curved 12 o'clock edge.
  double get topPadding => isRound ? size.height * 0.125 : 12.0;

  /// Bottom inset so the last item clears the 6 o'clock edge and page dots.
  double get bottomPadding => isRound ? size.height * 0.175 : 22.0;

  EdgeInsets get listPadding => EdgeInsets.fromLTRB(
        horizontalPadding,
        topPadding,
        horizontalPadding,
        bottomPadding,
      );
}

/// Wraps a scrollable watch list to support Galaxy Watch 4 Classic rotating bezel events.
class BezelScrollList extends StatefulWidget {
  final List<Widget> children;
  final EdgeInsets? padding;
  final ScrollPhysics? physics;

  const BezelScrollList({
    super.key,
    required this.children,
    this.padding,
    this.physics,
  });

  @override
  State<BezelScrollList> createState() => _BezelScrollListState();
}

class _BezelScrollListState extends State<BezelScrollList> {
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent && _scrollCtrl.hasClients) {
      final delta = event.scrollDelta.dy;
      final target = (_scrollCtrl.offset + delta)
          .clamp(0.0, _scrollCtrl.position.maxScrollExtent);
      _scrollCtrl.animateTo(
        target,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final layout = WatchLayout.of(context);
    return Listener(
      onPointerSignal: _onPointerSignal,
      child: ListView(
        controller: _scrollCtrl,
        padding: widget.padding ?? layout.listPadding,
        physics: widget.physics ??
            const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
        children: widget.children,
      ),
    );
  }
}

class WatchHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool showOnlineDot;

  const WatchHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showOnlineDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showOnlineDot) ...[
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: DaTheme.green,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: DaTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (subtitle != null && subtitle!.isNotEmpty)
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: DaTheme.greenBright,
              ),
            ),
        ],
      ),
    );
  }
}

class WatchEmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const WatchEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 24, color: DaTheme.greenBright),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10,
                color: DaTheme.textSecondary,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 9),
              FilledButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
