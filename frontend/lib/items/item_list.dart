import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_client.dart';
import '../state/models.dart';
import '../state/providers.dart';
import '../stock/adjustment_sheet.dart';
import '../stock/scan_screen.dart';
import '../theme/colors.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';
import 'item_detail.dart';
import 'item_edit.dart';

class ItemList extends ConsumerStatefulWidget {
  const ItemList({super.key});

  @override
  ConsumerState<ItemList> createState() => _ItemListState();
}

class _ItemListState extends ConsumerState<ItemList> {
  late final _search = TextEditingController(
    text: ref.read(itemQueryProvider).search,
  );
  final Set<String> _removed = {};
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 250),
      () => ref.read(itemQueryProvider.notifier).search(text),
    );
  }

  Future<bool> _confirmDelete(Item item) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text('Delete ${item.name}?'),
        content: const Text('Its stock history will be deleted too.'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;
    try {
      await ref.read(inventoryProvider).delete(item.id);
      HapticFeedback.mediumImpact();
      setState(() => _removed.add(item.id));
      return true;
    } on ApiException catch (error) {
      if (mounted) await showError(context, error.message);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemsProvider);
    final query = ref.watch(itemQueryProvider);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final accent = LagerTheme.accentOf(context);

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Items'),
            border: null,
            backgroundColor: CupertinoColors.systemGroupedBackground,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  onPressed: () => openScanner(context),
                  child: const Icon(
                    CupertinoIcons.barcode_viewfinder,
                    semanticLabel: 'Scan',
                  ),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.only(left: 8),
                  onPressed: () => openItemEditor(context),
                  child: const Icon(
                    CupertinoIcons.add_circled_solid,
                    semanticLabel: 'New item',
                  ),
                ),
              ],
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SearchHeader(
              search: _search,
              onSearch: _onSearch,
              chips: [
                FilterChip(
                  label: 'All',
                  active:
                      query.filter == StockFilter.all && query.category == null,
                  onTap: () => ref
                      .read(itemQueryProvider.notifier)
                      .filter(StockFilter.all),
                ),
                FilterChip(
                  label: 'Low stock',
                  active: query.filter == StockFilter.low,
                  onTap: () => ref
                      .read(itemQueryProvider.notifier)
                      .filter(StockFilter.low),
                ),
                FilterChip(
                  label: 'Out of stock',
                  active: query.filter == StockFilter.out,
                  onTap: () => ref
                      .read(itemQueryProvider.notifier)
                      .filter(StockFilter.out),
                ),
                for (final category in categories)
                  FilterChip(
                    label: category,
                    active: query.category == category,
                    onTap: () =>
                        ref.read(itemQueryProvider.notifier).category(category),
                  ),
              ],
            ),
          ),
          CupertinoSliverRefreshControl(
            onRefresh: () async {
              ref.read(inventoryProvider).refreshAll();
              await ref.read(itemsProvider.future);
            },
          ),
          switch (items) {
            AsyncData(:final value) => () {
              final visible = [
                for (final item in value)
                  if (!_removed.contains(item.id)) item,
              ];
              if (visible.isEmpty) {
                return SliverToBoxAdapter(
                  child: EmptyState(
                    icon:
                        query.search.isEmpty && query.filter == StockFilter.all
                        ? CupertinoIcons.cube_box
                        : CupertinoIcons.search,
                    title:
                        query.search.isEmpty && query.filter == StockFilter.all
                        ? 'No items yet'
                        : 'Nothing matches',
                    body:
                        query.search.isEmpty && query.filter == StockFilter.all
                        ? 'Add your first item or scan a barcode to start.'
                        : 'Try another search or filter.',
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                sliver: SliverList.separated(
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = visible[index];
                    return Dismissible(
                      key: ValueKey(item.id),
                      background: _SwipeAction(
                        color: accent.color,
                        icon: CupertinoIcons.plus_slash_minus,
                        label: 'Quick adjust',
                        alignment: Alignment.centerLeft,
                      ),
                      secondaryBackground: const _SwipeAction(
                        color: LagerColors.danger,
                        icon: CupertinoIcons.trash_fill,
                        label: 'Delete',
                        alignment: Alignment.centerRight,
                      ),
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.startToEnd) {
                          HapticFeedback.selectionClick();
                          await showAdjustment(context, item);
                          return false;
                        }
                        return _confirmDelete(item);
                      },
                      child: ItemRow(
                        item: item,
                        onTap: () => openItemDetail(context, item.id),
                      ),
                    );
                  },
                ),
              );
            }(),
            AsyncError(:final error) => SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverToBoxAdapter(
                child: ErrorBanner(
                  message: '$error',
                  onRetry: () => ref.invalidate(itemsProvider),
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

class _SearchHeader extends SliverPersistentHeaderDelegate {
  _SearchHeader({
    required this.search,
    required this.onSearch,
    required this.chips,
  });

  final TextEditingController search;
  final ValueChanged<String> onSearch;
  final List<Widget> chips;

  @override
  double get minExtent => 112;

  @override
  double get maxExtent => 112;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: CupertinoColors.systemGroupedBackground.resolveFrom(context),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: CupertinoSearchTextField(
              controller: search,
              onChanged: onSearch,
              placeholder: 'Name, SKU or barcode',
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: chips.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, index) => Center(child: chips[index]),
            ),
          ),
          const Spacer(),
          Container(
            height: 2,
            color: overlapsContent || shrinkOffset > 0
                ? LagerColors.cardBorder.resolveFrom(context)
                : const Color(0x00000000),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _SearchHeader oldDelegate) =>
      oldDelegate.chips != chips || oldDelegate.search != search;
}

class _SwipeAction extends StatelessWidget {
  const _SwipeAction({
    required this.color,
    required this.icon,
    required this.label,
    required this.alignment,
  });

  final Color color;
  final IconData icon;
  final String label;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final on = onColor(color);
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: on),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: on,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class ItemRow extends StatelessWidget {
  const ItemRow({super.key, required this.item, required this.onTap});

  final Item item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${item.name}, ${item.quantity} in stock',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: cardDecoration(context),
          child: Row(
            children: [
              ItemThumb(name: item.name, imageUrl: item.imageUrl),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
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
                      item.sku,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontFamily: LagerColors.mono,
                        fontFamilyFallback: LagerColors.monoFallback,
                        color: CupertinoColors.secondaryLabel.resolveFrom(
                          context,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              QuantityBadge(quantity: item.quantity, status: item.status),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showError(BuildContext context, String message) =>
    showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Something went wrong'),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );

Future<Item?> pickItem(BuildContext context) => showCupertinoSheet<Item>(
  context: context,
  scrollableBuilder: (context, controller) =>
      _ItemPicker(controller: controller),
);

class _ItemPicker extends ConsumerStatefulWidget {
  const _ItemPicker({required this.controller});

  final ScrollController controller;

  @override
  ConsumerState<_ItemPicker> createState() => _ItemPickerState();
}

class _ItemPickerState extends ConsumerState<_ItemPicker> {
  String _search = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemSearchProvider(_search));
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Choose an item'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: CupertinoSearchTextField(
                autofocus: true,
                placeholder: 'Name, SKU or barcode',
                onChanged: (text) {
                  _debounce?.cancel();
                  _debounce = Timer(
                    const Duration(milliseconds: 250),
                    () => setState(() => _search = text),
                  );
                },
              ),
            ),
            Expanded(
              child: switch (items) {
                AsyncData(:final value) when value.isEmpty => const EmptyState(
                  icon: CupertinoIcons.search,
                  title: 'Nothing found',
                  body: 'Try a different name or SKU.',
                ),
                AsyncData(:final value) => ListView.separated(
                  controller: widget.controller,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: value.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => ItemRow(
                    item: value[index],
                    onTap: () => Navigator.pop(context, value[index]),
                  ),
                ),
                AsyncError(:final error) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: ErrorBanner(message: '$error'),
                ),
                _ => const Center(child: CupertinoActivityIndicator()),
              },
            ),
          ],
        ),
      ),
    );
  }
}
