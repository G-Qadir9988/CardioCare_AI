import 'package:flutter/material.dart';

/// A floating, pill-styled bottom navigation bar shared across the app's
/// 5 main tabs (Home, History, Chat, Education, Profile).
///
/// Replaces the plain stock BottomNavigationBar that used to be
/// duplicated in every screen -- this is a single source of truth so the
/// nav bar looks and behaves identically everywhere, and any future
/// styling change only needs to happen in one place.
class AppBottomNavBar extends StatelessWidget {
  final int currentIndex;

  const AppBottomNavBar({super.key, required this.currentIndex});

  static const Color _primaryBlue = Color(0xFF0082FB);

  static const List<_NavItemData> _items = [
    _NavItemData(
      activeIcon: Icons.home_rounded,
      outlineIcon: Icons.home_outlined,
      label: 'Home',
      route: '/home',
    ),
    _NavItemData(
      activeIcon: Icons.calendar_month_rounded,
      outlineIcon: Icons.calendar_month_outlined,
      label: 'History',
      route: '/history',
    ),
    _NavItemData(
      activeIcon: Icons.chat_bubble_rounded,
      outlineIcon: Icons.chat_bubble_outline_rounded,
      label: 'Chat',
      route: '/chat',
    ),
    _NavItemData(
      activeIcon: Icons.school_rounded,
      outlineIcon: Icons.school_outlined,
      label: 'Education',
      route: '/education',
    ),
    _NavItemData(
      activeIcon: Icons.person_rounded,
      outlineIcon: Icons.person_outline_rounded,
      label: 'Profile',
      route: '/profile',
    ),
  ];

  void _handleTap(BuildContext context, int index) {
    if (index == currentIndex) return; // already on this tab
    Navigator.pushReplacementNamed(context, _items[index].route);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.10),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: List.generate(_items.length, (index) {
              final bool isActive = index == currentIndex;
              final item = _items[index];

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _handleTap(context, index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: isActive ? const Color(0xFFEFF6FF) : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isActive ? item.activeIcon : item.outlineIcon,
                          size: 22,
                          color: isActive ? _primaryBlue : Colors.grey.shade500,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                            color: isActive ? _primaryBlue : Colors.grey.shade500,
                          ),
                        ),
                        const SizedBox(height: 3),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          width: isActive ? 16 : 0,
                          height: 3,
                          decoration: BoxDecoration(
                            color: _primaryBlue,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItemData {
  final IconData activeIcon;
  final IconData outlineIcon;
  final String label;
  final String route;

  const _NavItemData({
    required this.activeIcon,
    required this.outlineIcon,
    required this.label,
    required this.route,
  });
}
