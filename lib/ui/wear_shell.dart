import 'package:flutter/material.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'views/feed_view.dart';
import 'views/saved_view.dart';
import 'views/search_view.dart';
import 'views/settings_view.dart';
import 'views/setup_view.dart';

class WearShell extends StatefulWidget {
  final AppController controller;

  const WearShell({super.key, required this.controller});

  @override
  State<WearShell> createState() => _WearShellState();
}

class _WearShellState extends State<WearShell> {
  final PageController _pageCtrl = PageController();
  int _pageIndex = 0;

  static const _navItems = [
    (icon: Icons.explore_rounded, label: 'Akış'),
    (icon: Icons.search_rounded, label: 'Ara'),
    (icon: Icons.favorite_rounded, label: 'Favori'),
    (icon: Icons.settings_rounded, label: 'Ayar'),
  ];

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index == _pageIndex) return;
    _pageCtrl.animateToPage(
      index,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;

        if (ctrl.authStatus == AuthStatus.initializing) {
          return const Scaffold(
            backgroundColor: DaTheme.bg,
            body: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: DaTheme.green,
              ),
            ),
          );
        }

        if (ctrl.authStatus == AuthStatus.unconfigured ||
            (ctrl.authStatus == AuthStatus.error && !ctrl.isConnected)) {
          return SetupView(controller: ctrl);
        }

        return Scaffold(
          backgroundColor: DaTheme.bg,
          body: Stack(
            children: [
              PageView(
                controller: _pageCtrl,
                onPageChanged: (i) => setState(() => _pageIndex = i),
                children: [
                  FeedView(controller: ctrl),
                  SearchView(controller: ctrl),
                  SavedView(controller: ctrl),
                  SettingsView(controller: ctrl),
                ],
              ),
              // Interactive bottom pill bar so users can tap (not just swipe) on GW4 Classic
              Positioned(
                bottom: 4,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xE6111613),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: DaTheme.border,
                        width: 0.7,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(_navItems.length, (i) {
                        final active = i == _pageIndex;
                        return GestureDetector(
                          onTap: () => _goTo(i),
                          behavior: HitTestBehavior.opaque,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? DaTheme.green
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              _navItems[i].icon,
                              size: 13.5,
                              color: active
                                  ? Colors.black
                                  : DaTheme.textSecondary,
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
