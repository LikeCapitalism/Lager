import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../items/item_detail.dart';
import '../items/item_edit.dart';
import '../items/item_list.dart';
import '../state/app_state.dart';
import '../state/models.dart';
import '../state/providers.dart';
import '../stock/adjustment_sheet.dart';
import '../stock/scan_screen.dart';
import '../theme/colors.dart';
import '../utils/format.dart';
import '../utils/money.dart';
import '../widgets/common.dart';
import '../widgets/option_card.dart';
import '../widgets/stat_tile.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspace = ref.watch(workspaceProvider);
    final user = ref.watch(
      appStateProvider.select((s) => s.session?.user.name ?? ''),
    );
    final stats = ref.watch(statsProvider);
    final activity = ref.watch(activityProvider);
    final label = CupertinoColors.label.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      child: CustomScrollView(
        slivers: [
          CupertinoSliverRefreshControl(
            onRefresh: () async {
              ref.read(inventoryProvider).refreshAll();
              await ref.read(statsProvider.future);
            },
          ),
          SliverSafeArea(
            bottom: false,
            sliver: SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${greeting(DateTime.now())}, ${user.split(' ').first}',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                        color: label,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      workspace?.name ?? '',
                      style: TextStyle(fontSize: 17, color: secondary),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 136,
              child: switch (stats) {
                AsyncData(:final value) => _StatsRow(stats: value),
                AsyncError(:final error) => Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: ErrorBanner(
                    message: '$error',
                    onRetry: () => ref.invalidate(statsProvider),
                  ),
                ),
                _ => const Center(child: CupertinoActivityIndicator()),
              },
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(child: _QuickActions()),
          ),
          const SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(child: SectionLabel('Activity')),
          ),
          switch (activity) {
            AsyncData(:final value) when value.isEmpty =>
              const SliverToBoxAdapter(
                child: EmptyState(
                  icon: CupertinoIcons.arrow_up_arrow_down,
                  title: 'Nothing moved yet',
                  body:
                      'Scans, sales and restocks show up here as they happen.',
                ),
              ),
            AsyncData(:final value) => SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              sliver: SliverList.separated(
                itemCount: value.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) =>
                    _ActivityRow(movement: value[index]),
              ),
            ),
            AsyncError(:final error) => SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverToBoxAdapter(
                child: ErrorBanner(
                  message: '$error',
                  onRetry: () => ref.invalidate(activityProvider),
                ),
              ),
            ),
            _ => const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CupertinoActivityIndicator(),
              ),
            ),
          },
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      (
        'Total SKUs',
        '${stats.totalSkus}',
        CupertinoIcons.cube_box_fill,
        LagerColors.blue,
      ),
      (
        'Low stock',
        '${stats.lowStock + stats.outOfStock}',
        CupertinoIcons.exclamationmark_triangle_fill,
        stats.lowStock + stats.outOfStock > 0
            ? LagerColors.orange
            : LagerColors.green,
      ),
      (
        'Today',
        '${stats.todayMovements} moves',
        CupertinoIcons.arrow_up_arrow_down,
        LagerColors.teal,
      ),
      (
        'Value',
        Currency.of(stats.currency).format(stats.warehouseValueCents),
        CupertinoIcons.tag_fill,
        LagerColors.purple,
      ),
    ];
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      itemCount: tiles.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (context, index) {
        final (label, value, icon, color) = tiles[index];
        return SizedBox(
          width: 148,
          child: StatTile(label: label, value: value, icon: icon, color: color),
        );
      },
    );
  }
}

class _QuickActions extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> adjustPicked(MovementType type) async {
      final item = await pickItem(context);
      if (item != null && context.mounted) {
        await showAdjustment(context, item, initial: type);
      }
    }

    final actions = [
      (
        'Scan item',
        CupertinoIcons.barcode_viewfinder,
        LagerColors.blue,
        () => openScanner(context),
      ),
      (
        'New item',
        CupertinoIcons.plus_square_fill,
        LagerColors.green,
        () => openItemEditor(context),
      ),
      (
        'Stock count',
        CupertinoIcons.number_square_fill,
        LagerColors.orange,
        () => adjustPicked(MovementType.count),
      ),
      (
        'Transfer',
        CupertinoIcons.arrow_right_arrow_left_square_fill,
        LagerColors.purple,
        () => adjustPicked(MovementType.transfer),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Quick actions'),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 680 ? 4 : 2;
            const gap = 10.0;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (title, icon, color, onTap) in actions)
                  SizedBox(
                    width: width,
                    child: OptionCard(
                      title: title,
                      leading: OptionGlyph(icon: icon, color: color),
                      onTap: onTap,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.movement});

  final Movement movement;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final detail = [
      movement.type.label,
      if (movement.toLocation != null) '→ ${movement.toLocation}',
      if (movement.userName != null) movement.userName!,
      relativeTime(movement.createdAt),
    ].join(' · ');
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => openItemDetail(context, movement.itemId),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: cardDecoration(context),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    movement.itemName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: CupertinoColors.label.resolveFrom(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, color: secondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            DeltaBadge(delta: movement.delta),
          ],
        ),
      ),
    );
  }
}
