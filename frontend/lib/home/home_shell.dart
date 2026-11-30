import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../alerts/alerts_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../items/item_list.dart';
import '../services/api_client.dart';
import '../settings/settings_screen.dart';
import '../state/app_state.dart';
import '../state/providers.dart';
import '../theme/colors.dart';

final homeTabProvider = NotifierProvider<HomeTab, int>(HomeTab.new);

class HomeTab extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) => state = index;
}

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  final _controller = CupertinoTabController();

  @override
  void initState() {
    super.initState();
    _syncProfile();
  }

  Future<void> _syncProfile() async {
    try {
      final profile = await ref.read(authServiceProvider).me();
      if (!mounted) return;
      ref
          .read(appStateProvider.notifier)
          .replaceProfile(profile.user, profile.workspaces);
    } on ApiException {
      return;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(homeTabProvider, (_, index) => _controller.index = index);
    final badge = ref.watch(appStateProvider.select((s) => s.alertBadge));
    final alerts = badge ? ref.watch(alertsProvider).value?.length ?? 0 : 0;
    return CupertinoTabScaffold(
      controller: _controller,
      tabBar: CupertinoTabBar(
        backgroundColor: LagerColors.card
            .resolveFrom(context)
            .withValues(alpha: 0.94),
        border: Border(
          top: BorderSide(
            color: LagerColors.cardBorder.resolveFrom(context),
            width: 2,
          ),
        ),
        onTap: (index) => ref.read(homeTabProvider.notifier).select(index),
        items: [
          const BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.square_grid_2x2),
            activeIcon: Icon(CupertinoIcons.square_grid_2x2_fill),
            label: 'Dashboard',
          ),
          const BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.cube_box),
            activeIcon: Icon(CupertinoIcons.cube_box_fill),
            label: 'Items',
          ),
          BottomNavigationBarItem(
            icon: _Badged(
              count: alerts,
              child: const Icon(CupertinoIcons.bell),
            ),
            activeIcon: _Badged(
              count: alerts,
              child: const Icon(CupertinoIcons.bell_fill),
            ),
            label: 'Alerts',
          ),
          const BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.gear),
            activeIcon: Icon(CupertinoIcons.gear_solid),
            label: 'Settings',
          ),
        ],
      ),
      tabBuilder: (context, index) => CupertinoTabView(
        builder: (context) => switch (index) {
          0 => const DashboardScreen(),
          1 => const ItemList(),
          2 => const AlertsScreen(),
          _ => const SettingsScreen(),
        },
      ),
    );
  }
}

class _Badged extends StatelessWidget {
  const _Badged({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (count > 0)
          Positioned(
            right: -8,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              constraints: const BoxConstraints(minWidth: 18),
              decoration: BoxDecoration(
                color: LagerColors.danger,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: LagerColors.card.resolveFrom(context),
                  width: 2,
                ),
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
