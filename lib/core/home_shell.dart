import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/chat/chat_list_screen.dart';
import '../features/items/feed_screen.dart';
import '../features/profile/profile_screen.dart';
import 'theme.dart';

/// Bottom-nav shell hosting the top-level tabs plus a raised "sell" action
/// in the middle, matching the pop-art nav bar in design/Barakholka App.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tabIndex = 0;
  Timer? _chatRefreshTimer;

  static const _screens = [FeedScreen(), ChatListScreen(), ProfileScreen()];

  @override
  void initState() {
    super.initState();
    _chatRefreshTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => ref.invalidate(chatRoomsProvider),
    );
  }

  @override
  void dispose() {
    _chatRefreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final unreadChats = ref
        .watch(chatRoomsProvider)
        .valueOrNull
        ?.where((room) => room.unreadCount > 0)
        .length;
    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _tabIndex, children: _screens),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(28, 0, 28, 10),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: Container(
              height: 58,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: colorScheme.outline),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _NavItem(
                    icon: Icons.storefront_outlined,
                    selectedIcon: Icons.storefront,
                    iconAsset: 'assets/icons/shopping-cart.png',
                    label: 'Feed',
                    selected: _tabIndex == 0,
                    onTap: () => setState(() => _tabIndex = 0),
                  ),
                  _NavItem(
                    icon: Icons.chat_bubble_outline,
                    selectedIcon: Icons.chat_bubble,
                    iconAsset: 'assets/icons/paper-plane.png',
                    label: 'Chats',
                    badgeCount: unreadChats,
                    selected: _tabIndex == 1,
                    onTap: () {
                      ref.invalidate(chatRoomsProvider);
                      setState(() => _tabIndex = 1);
                    },
                  ),
                  _SellButton(onTap: () => context.push('/items/new')),
                  _NavItem(
                    icon: Icons.person_outline,
                    selectedIcon: Icons.person,
                    iconAsset: 'assets/icons/user.png',
                    label: 'Profile',
                    selected: _tabIndex == 2,
                    onTap: () => setState(() => _tabIndex = 2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SellButton extends StatelessWidget {
  const _SellButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: const Offset(0, -10),
      child: SizedBox(
        width: 48,
        height: 48,
        child: Material(
          color: AppColors.sage700,
          shape: CircleBorder(side: BorderSide(color: AppColors.text)),
          elevation: 0,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: const Center(
              child: Icon(Icons.add, color: Colors.white, size: 25),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    this.iconAsset,
    this.badgeCount,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String? iconAsset;
  final int? badgeCount;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = selected
        ? AppColors.accent500
        : colorScheme.onSurface.withValues(alpha: 0.6);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                if (iconAsset case final asset?)
                  ImageIcon(AssetImage(asset), color: color, size: 21)
                else
                  Icon(selected ? selectedIcon : icon, color: color, size: 21),
                if ((badgeCount ?? 0) > 0)
                  Positioned(
                    right: -10,
                    top: -8,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 17,
                        minHeight: 17,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.error,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        badgeCount! > 99 ? '99+' : '$badgeCount',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onError,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 1),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
