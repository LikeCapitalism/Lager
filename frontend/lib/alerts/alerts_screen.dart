import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../items/item_detail.dart';
import '../items/item_list.dart';
import '../services/api_client.dart';
import '../state/models.dart';
import '../state/providers.dart';
import '../stock/adjustment_sheet.dart';
import '../theme/colors.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';
import '../widgets/option_card.dart';

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  final Set<String> _dismissed = {};

  Future<void> _restock(StockAlert alert) async {
    try {
      final item = await ref.read(inventoryProvider).fetch(alert.itemId);
      if (!mounted) return;
      final target = alert.reorderPoint * 2 - alert.quantity;
      await showAdjustment(
        context,
        item,
        initial: MovementType.restock,
        suggested: target > 0 ? target : null,
      );
    } on ApiException catch (error) {
      if (mounted) await showError(context, error.message);
    }
  }

  Future<bool> _dismiss(StockAlert alert) async {
    try {
      await ref.read(inventoryProvider).dismissAlert(alert.itemId);
      HapticFeedback.lightImpact();
      setState(() => _dismissed.add(alert.itemId));
      return true;
    } on ApiException catch (error) {
      if (mounted) await showError(context, error.message);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final alerts = ref.watch(alertsProvider);
    final accent = LagerTheme.accentOf(context);
    final visible = [
      for (final alert in alerts.value ?? const <StockAlert>[])
        if (!_dismissed.contains(alert.itemId)) alert,
    ];
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      child: CustomScrollView(
        slivers: [
          const CupertinoSliverNavigationBar(
            largeTitle: Text('Alerts'),
            border: null,
            backgroundColor: CupertinoColors.systemGroupedBackground,
          ),
          CupertinoSliverRefreshControl(
            onRefresh: () async {
              setState(_dismissed.clear);
              ref.invalidate(alertsProvider);
              await ref.read(alertsProvider.future);
            },
          ),
          switch (alerts) {
            AsyncError(:final error) => SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverToBoxAdapter(
                child: ErrorBanner(
                  message: '$error',
                  onRetry: () => ref.invalidate(alertsProvider),
                ),
              ),
            ),
            AsyncData() when visible.isEmpty => const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: EmptyState(
                  icon: CupertinoIcons.checkmark_seal_fill,
                  title: 'Alles auf Lager.',
                  body: 'Everything in stock.',
                  color: LagerColors.success,
                ),
              ),
            ),
            AsyncData() => SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              sliver: SliverList.list(
                children: [
                  SectionLabel(
                    'Low stock',
                    trailing: Pill(
                      label: '${visible.length}',
                      color: visible.any((a) => a.quantity <= 0)
                          ? LagerColors.danger
                          : LagerColors.warning,
                    ),
                  ),
                  for (final alert in visible)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Dismissible(
                        key: ValueKey(alert.itemId),
                        background: const _DismissBackground(
                          alignment: Alignment.centerLeft,
                        ),
                        secondaryBackground: const _DismissBackground(
                          alignment: Alignment.centerRight,
                        ),
                        confirmDismiss: (_) => _dismiss(alert),
                        child: OptionCard(
                          title: alert.name,
                          subtitle: alert.quantity <= 0
                              ? 'Out of stock · reorder at ${alert.reorderPoint}'
                              : '${alert.quantity} left · reorder at ${alert.reorderPoint}',
                          leading: OptionGlyph(
                            icon: alert.quantity <= 0
                                ? CupertinoIcons.xmark_octagon_fill
                                : CupertinoIcons.exclamationmark_triangle_fill,
                            color: alert.quantity <= 0
                                ? LagerColors.danger
                                : LagerColors.warning,
                          ),
                          trailing: Pill(
                            label: 'Restock now',
                            color: accent.color,
                            onTap: () => _restock(alert),
                          ),
                          onTap: () => openItemDetail(context, alert.itemId),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Swipe an alert away to snooze it until the next stock movement.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: CupertinoColors.secondaryLabel.resolveFrom(
                          context,
                        ),
                      ),
                    ),
                  ),
                ],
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

class _DismissBackground extends StatelessWidget {
  const _DismissBackground({required this.alignment});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: CupertinoColors.systemGrey.resolveFrom(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(CupertinoIcons.bell_slash_fill, color: Color(0xFFFFFFFF)),
          SizedBox(width: 8),
          Text(
            'Dismiss',
            style: TextStyle(
              color: Color(0xFFFFFFFF),
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
