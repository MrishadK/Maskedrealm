import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'dashboard.dart';
import 'game/minigames_page.dart';
import 'home_page.dart';
import 'profile_page.dart';
import 'providers/home_provider.dart';
import 'providers/vault_provider.dart';
import 'theme/app_theme.dart';
import 'widgets/otaku_widgets.dart';

class MainNav extends StatefulWidget {
  const MainNav({super.key});

  @override
  State<MainNav> createState() => _MainNavState();
}

class _MainNavState extends State<MainNav> {
  int _currentIndex = 0;

  static const List<Widget> _pages = [
    HomePage(),
    Dashboard(),
    MinigamesPage(),
    ProfilePage(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<HomeProvider>().initLoad();
      context.read<VaultProvider>().init();
    });
  }

  void _onTabSelected(int index) {
    if (_currentIndex == index) return;
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.otaku;
    final vaultCount = context.select<VaultProvider, int>((v) => v.totalShows);

    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: _pages,
          ),

          // Floating Frosted-Glass Navigation Dock
          Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: OtakuGlass(
                    borderRadius: BorderRadius.circular(26),
                    blur: 22,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        _navItem(
                          index: 0,
                          icon: Icons.explore_outlined,
                          activeIcon: Icons.explore_rounded,
                          label: 'Discover',
                        ),
                        _navItem(
                          index: 1,
                          icon: Icons.bookmarks_outlined,
                          activeIcon: Icons.bookmarks_rounded,
                          label: 'Vault',
                          badgeCount: vaultCount,
                        ),
                        _navItem(
                          index: 2,
                          icon: Icons.sports_esports_outlined,
                          activeIcon: Icons.sports_esports_rounded,
                          label: 'Arcade',
                        ),
                        _navItem(
                          index: 3,
                          icon: Icons.person_outline_rounded,
                          activeIcon: Icons.person_rounded,
                          label: 'Profile',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    int badgeCount = 0,
  }) {
    final p = context.otaku;
    final isActive = _currentIndex == index;

    return Expanded(
      child: GestureDetector(
        onTap: () => _onTabSelected(index),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: isActive
                ? p.accent.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            border: isActive
                ? Border.all(
                    color: p.accent.withValues(alpha: 0.3),
                    width: 1,
                  )
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      isActive ? activeIcon : icon,
                      key: ValueKey('${index}_$isActive'),
                      color: isActive ? p.accent : p.textMuted,
                      size: 22,
                    ),
                  ),
                  if (badgeCount > 0)
                    Positioned(
                      right: -10,
                      top: -5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: isActive ? p.accent : p.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isActive ? p.accent : p.border,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          badgeCount > 99 ? '99+' : '$badgeCount',
                          style: AppTheme.bodyFont(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: isActive ? Colors.white : p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.bodyFont(
                  fontSize: 10.5,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive ? p.accent : p.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
