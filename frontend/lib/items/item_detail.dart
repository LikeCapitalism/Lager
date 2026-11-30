import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_client.dart';
import '../state/models.dart';
import '../state/providers.dart';
import '../stock/adjustment_sheet.dart';
import '../theme/colors.dart';
import '../theme/palette.dart';
import '../utils/format.dart';
import '../utils/money.dart';
import '../widgets/chunky_button.dart';
import '../widgets/common.dart';
import '../widgets/option_card.dart';
import '../widgets/sparkline.dart';
import 'item_edit.dart';
import 'item_list.dart';

Future<void> openItemDetail(BuildContext context, String id) =>
    Navigator.of(context)
        .push(CupertinoPageRoute<void>(builder: (_) => ItemDetail(itemId: id)));

class ItemDetail extends ConsumerStatefulWidget {
  const ItemDetail({super.key, required this.itemId});

  final String itemId;

  @override
  ConsumerState<ItemDetail> createState() => _ItemDetailState();
}

class _ItemDetailState extends ConsumerState<ItemDetail> {
  bool _variantsOpen = false;

  Future<void> _editField(
    Item item, {
    required String label,
    required String initial,
    required String key,
    TextInputType? keyboard,
    Object? Function(String text)? parse,
  }) async {
    final controller = TextEditingController(text: initial);
    final value = await showCupertinoDialog<String>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(label),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: controller,
            autofocus: true,
            keyboardType: keyboard,
            onSubmitted: (text) => Navigator.pop(context, text),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    final parsed = parse == null
        ? (value.trim().isEmpty ? null : value.trim())
        : parse(value);
    if (parse != null && parsed == null) {
      await showError(context, 'Enter a valid number.');
      return;
    }
    if (key == 'sku' && parsed == null) {
      await showError(context, 'SKU cannot be empty.');
      return;
    }
    try {
      await ref.read(inventoryProvider).update(item.id, {key: parsed});
      HapticFeedback.lightImpact();
    } on ApiException catch (error) {
      if (mounted) await showError(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = ref.watch(itemProvider(widget.itemId));
    final currency = Currency.of(
      ref.watch(workspaceProvider)?.currency ?? 'EUR',
    );
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      navigationBar: CupertinoNavigationBar(
        previousPageTitle: 'Back',
        border: null,
        backgroundColor: CupertinoColors.systemGroupedBackground,
        trailing: item.hasValue
            ? CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => openItemEditor(context, item: item.value),
                child: const Text('Edit'),
              )
            : null,
      ),
      child: switch (item) {
        AsyncData(:final value) => _body(value, currency),
        AsyncError(:final error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ErrorBanner(
              message: '$error',
              onRetry: () => ref.invalidate(itemProvider(widget.itemId)),
            ),
          ),
        ),
        _ => const Center(child: CupertinoActivityIndicator()),
      },
    );
  }

  Widget _body(Item item, Currency currency) {
    final label = CupertinoColors.label.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final List<
      (String, String, String, TextInputType?, Object? Function(String)?)
    >
    cells = [
      ('SKU', item.sku, 'sku', null, null),
      ('Category', item.category ?? '—', 'category', null, null),
      ('Barcode', item.barcode ?? '—', 'barcode', null, null),
      (
        'Reorder point',
        '${item.reorderPoint}',
        'reorderPoint',
        TextInputType.number,
        (String text) => int.tryParse(text.trim()),
      ),
      (
        'Unit cost',
        currency.format(item.unitCostCents),
        'unitCostCents',
        const TextInputType.numberWithOptions(decimal: true),
        parseCents,
      ),
      ('Supplier', item.supplier ?? '—', 'supplier', null, null),
    ];
    String initialFor(String key) => switch (key) {
      'sku' => item.sku,
      'category' => item.category ?? '',
      'barcode' => item.barcode ?? '',
      'reorderPoint' => '${item.reorderPoint}',
      'unitCostCents' => centsToText(item.unitCostCents),
      _ => item.supplier ?? '',
    };

    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverSafeArea(
                bottom: false,
                sliver: SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  sliver: SliverList.list(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                color: label,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          ItemThumb(
                            name: item.name,
                            imageUrl: item.imageUrl,
                            size: 56,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          QuantityBadge(
                            quantity: item.quantity,
                            status: item.status,
                          ),
                          const SizedBox(width: 10),
                          Text(switch (item.status) {
                            'out' => 'Out of stock',
                            'low' => 'Running low',
                            _ => 'In stock',
                          }, style: TextStyle(fontSize: 15, color: secondary)),
                          if (item.location != null) ...[
                            Text(' · ', style: TextStyle(color: secondary)),
                            Flexible(
                              child: Text(
                                item.location!,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  color: secondary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 20),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          const gap = 10.0;
                          final width = (constraints.maxWidth - gap) / 2;
                          return Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: [
                              for (final (name, value, key, keyboard, parse)
                                  in cells)
                                SizedBox(
                                  width: width,
                                  child: OptionCard(
                                    title: value,
                                    subtitle: name,
                                    mono: key == 'sku' || key == 'barcode',
                                    onTap: () => _editField(
                                      item,
                                      label: name,
                                      initial: initialFor(key),
                                      key: key,
                                      keyboard: keyboard,
                                      parse: parse,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SectionLabel('Stock history'),
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                        decoration: cardDecoration(context),
                        clipBehavior: Clip.antiAlias,
                        child: item.history.length < 2
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 24,
                                ),
                                child: Text(
                                  'History appears after a few movements.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: secondary,
                                  ),
                                ),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Sparkline(
                                    values: [
                                      for (final p in item.history) p.quantity,
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Text(
                                        relativeTime(
                                          item.history.first.at.toLocal(),
                                        ),
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: secondary,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        'now ${item.quantity}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: LagerTheme.accentOf(context)
                                              .color,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 16),
                      _variants(item),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: CupertinoColors.systemGroupedBackground.resolveFrom(context),
            border: Border(
              top: BorderSide(
                color: LagerColors.cardBorder.resolveFrom(context),
                width: 2,
              ),
            ),
          ),
          padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomPadding),
          child: ChunkyButton(
            label: 'Adjust stock',
            icon: CupertinoIcons.plus_slash_minus,
            onPressed: () => showAdjustment(context, item),
          ),
        ),
      ],
    );
  }

  Widget _variants(Item item) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Container(
      decoration: cardDecoration(context),
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: item.variants.isEmpty
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    setState(() => _variantsOpen = !_variantsOpen);
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  OptionGlyph(
                    icon: CupertinoIcons.square_stack_3d_up_fill,
                    color: LagerColors.purple,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      item.variants.isEmpty
                          ? 'No variants'
                          : '${item.variants.length} variants',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.label.resolveFrom(context),
                      ),
                    ),
                  ),
                  if (item.variants.isNotEmpty)
                    AnimatedRotation(
                      turns: _variantsOpen ? 0.5 : 0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        CupertinoIcons.chevron_down,
                        size: 18,
                        color: secondary,
                      ),
                    ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _variantsOpen
                ? Column(
                    children: [
                      for (final variant in item.variants)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: LagerColors.cardBorder.resolveFrom(
                                  context,
                                ),
                                width: 2,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      variant.name,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: CupertinoColors.label
                                            .resolveFrom(context),
                                      ),
                                    ),
                                    Text(
                                      variant.sku,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontFamily: LagerColors.mono,
                                        fontFamilyFallback:
                                            LagerColors.monoFallback,
                                        color: secondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${variant.quantity}',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: CupertinoColors.label.resolveFrom(
                                    context,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}
