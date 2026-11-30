import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../items/item_list.dart';
import '../services/api_client.dart';
import '../state/app_state.dart';
import '../state/models.dart';
import '../state/providers.dart';
import '../theme/colors.dart';
import '../theme/palette.dart';
import '../utils/money.dart';
import '../widgets/common.dart';
import '../widgets/option_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final session = state.session;
    final workspace = session?.workspace;
    if (session == null || workspace == null) return const SizedBox.shrink();
    final accent = LagerTheme.accentOf(context);
    final app = ref.read(appStateProvider.notifier);
    final inventory = ref.read(inventoryProvider);
    final grey = CupertinoColors.systemGrey.resolveFrom(context);
    final chevron = Icon(CupertinoIcons.chevron_forward, size: 18, color: grey);

    Future<void> guarded(Future<void> Function() action) async {
      try {
        await action();
      } on ApiException catch (error) {
        if (context.mounted) await showError(context, error.message);
      }
    }

    Future<void> rename() async {
      final name = await _prompt(
        context,
        title: 'Workspace name',
        initial: workspace.name,
      );
      if (name == null || name.trim().isEmpty) return;
      await guarded(() => inventory.updateWorkspace({'name': name.trim()}));
    }

    Future<void> pickCurrency() async {
      final options = {
        ...Currency.suggested().map((c) => c.code),
        workspace.currency,
      };
      final code = await showCupertinoModalPopup<String>(
        context: context,
        builder: (context) => CupertinoActionSheet(
          title: const Text('Currency'),
          actions: [
            for (final code in options)
              CupertinoActionSheetAction(
                isDefaultAction: code == workspace.currency,
                onPressed: () => Navigator.pop(context, code),
                child: Text(
                  '${Currency.of(code).name} (${Currency.of(code).symbol})',
                ),
              ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ),
      );
      if (code == null || code == workspace.currency) return;
      await guarded(() => inventory.updateWorkspace({'currency': code}));
    }

    Future<void> switchWorkspace() async {
      final id = await showCupertinoModalPopup<String>(
        context: context,
        builder: (context) => CupertinoActionSheet(
          title: const Text('Switch workspace'),
          actions: [
            for (final w in session.workspaces)
              CupertinoActionSheetAction(
                isDefaultAction: w.id == workspace.id,
                onPressed: () => Navigator.pop(context, w.id),
                child: Text(w.name),
              ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ),
      );
      if (id != null && id != workspace.id) app.switchWorkspace(id);
    }

    Future<void> export() async {
      await guarded(() async {
        final csv = await inventory.exportCsv();
        await Clipboard.setData(ClipboardData(text: csv));
        HapticFeedback.mediumImpact();
        if (!context.mounted) return;
        final rows = csv.split('\n').length - 1;
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Copied as CSV'),
            content: Text(
              '$rows items are on your clipboard, ready to paste into a spreadsheet.',
            ),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      });
    }

    Future<void> editServer() async {
      final url = await _prompt(
        context,
        title: 'Server',
        initial: state.serverUrl,
        message: 'Changing the server signs you out.',
      );
      if (url == null || url.trim().isEmpty || url.trim() == state.serverUrl) {
        return;
      }
      app
        ..signOut()
        ..setServer(url);
    }

    Future<void> deleteWorkspace() async {
      final confirmed = await _confirm(
        context,
        title: 'Delete ${workspace.name}?',
        message: 'Every item, movement and alert in this workspace is deleted for everyone. This cannot be undone.',
        action: 'Delete workspace',
      );
      if (confirmed) await guarded(inventory.deleteWorkspace);
    }

    Future<void> signOut({required bool everywhere}) async {
      final confirmed = await _confirm(
        context,
        title: everywhere ? 'Sign out everywhere?' : 'Sign out?',
        message: everywhere
            ? 'Every device signed in to your account will need to sign in again.'
            : 'You can sign back in at any time.',
        action: 'Sign out',
      );
      if (!confirmed) return;
      if (everywhere) {
        await guarded(ref.read(authServiceProvider).revokeSessions);
      }
      app.signOut();
    }

    Widget card(
      String title, {
      String? subtitle,
      required IconData icon,
      required Color color,
      VoidCallback? onTap,
      Widget? trailing,
      OptionTone? tone,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OptionCard(
        title: title,
        subtitle: subtitle,
        leading: OptionGlyph(icon: icon, color: color),
        trailing: trailing ?? (onTap == null ? null : chevron),
        tone: tone,
        onTap: onTap,
      ),
    );

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      child: CustomScrollView(
        slivers: [
          const CupertinoSliverNavigationBar(
            largeTitle: Text('Settings'),
            border: null,
            backgroundColor: CupertinoColors.systemGroupedBackground,
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
            sliver: SliverList.list(
              children: [
                const SectionLabel('Workspace'),
                card(
                  workspace.name,
                  subtitle: 'Name',
                  icon: CupertinoIcons.building_2_fill,
                  color: accent.color,
                  onTap: workspace.canManage ? rename : null,
                ),
                card(
                  workspace.businessType.label,
                  subtitle: 'Business type',
                  icon: CupertinoIcons.bag_fill,
                  color: LagerColors.orange,
                  trailing: Text(
                    workspace.businessType.emoji,
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
                card(
                  Currency.of(workspace.currency).name,
                  subtitle:
                      '${workspace.currency} · ${Currency.of(workspace.currency).format(123456)}',
                  icon: CupertinoIcons.money_dollar_circle_fill,
                  color: LagerColors.green,
                  onTap: workspace.canManage ? pickCurrency : null,
                ),
                if (session.workspaces.length > 1)
                  card(
                    'Switch workspace',
                    subtitle: '${session.workspaces.length} workspaces',
                    icon: CupertinoIcons.arrow_2_squarepath,
                    color: LagerColors.indigo,
                    onTap: switchWorkspace,
                  ),
                const SectionLabel('Account'),
                card(
                  session.user.name,
                  subtitle: session.user.email,
                  icon: CupertinoIcons.person_crop_circle_fill,
                  color: LagerColors.blue,
                  trailing: Pill(
                    label: workspace.role.label.split(' /').first,
                    color: LagerColors.blue,
                  ),
                ),
                const SectionLabel('Appearance'),
                Row(
                  children: [
                    for (final (index, (choice, label, icon)) in [
                      (
                        ThemeChoice.system,
                        'System',
                        CupertinoIcons.circle_lefthalf_fill,
                      ),
                      (ThemeChoice.light, 'Light', CupertinoIcons.sun_max_fill),
                      (ThemeChoice.dark, 'Dark', CupertinoIcons.moon_fill),
                    ].indexed) ...[
                      if (index > 0) const SizedBox(width: 10),
                      Expanded(
                        child: _ThemeOption(
                          label: label,
                          icon: icon,
                          selected: state.theme == choice,
                          onTap: () => app.setTheme(choice),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: cardDecoration(context),
                  child: AccentGrid(
                    current: state.accent,
                    onPick: (picked) {
                      app.setAccent(picked.name);
                      if (workspace.canManage) {
                        guarded(
                          () => inventory.updateWorkspace({
                            'accent': picked.name,
                          }),
                        );
                      }
                    },
                  ),
                ),
                const SectionLabel('Notifications'),
                card(
                  'Low stock badge',
                  subtitle: 'Show the alert count on the Alerts tab',
                  icon: CupertinoIcons.bell_fill,
                  color: LagerColors.danger,
                  trailing: CupertinoSwitch(
                    value: state.alertBadge,
                    activeTrackColor: accent.color,
                    onChanged: app.setAlertBadge,
                  ),
                ),
                const SectionLabel('Data & Export'),
                card(
                  'Export items as CSV',
                  subtitle: 'Copies every item to your clipboard',
                  icon: CupertinoIcons.doc_on_clipboard_fill,
                  color: LagerColors.teal,
                  onTap: export,
                ),
                card(
                  'Server',
                  subtitle: state.serverUrl,
                  icon: CupertinoIcons.cloud_fill,
                  color: LagerColors.purple,
                  onTap: editServer,
                ),
                const SectionLabel('About'),
                card(
                  'Lager 1.0.0',
                  subtitle: 'Alles im Griff.',
                  icon: CupertinoIcons.cube_box_fill,
                  color: accent.color,
                ),
                const SizedBox(height: 24),
                card(
                  'Sign out',
                  icon: CupertinoIcons.square_arrow_right,
                  color: LagerColors.danger,
                  tone: OptionTone.wrong,
                  onTap: () => signOut(everywhere: false),
                ),
                card(
                  'Sign out everywhere',
                  icon: CupertinoIcons.device_phone_portrait,
                  color: LagerColors.danger,
                  tone: OptionTone.wrong,
                  onTap: () => signOut(everywhere: true),
                ),
                if (workspace.role == Role.owner)
                  card(
                    'Delete workspace',
                    icon: CupertinoIcons.trash_fill,
                    color: LagerColors.danger,
                    tone: OptionTone.wrong,
                    onTap: deleteWorkspace,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = LagerTheme.accentOf(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected
                ? Color.alphaBlend(
                    accent.soft,
                    LagerColors.card.resolveFrom(context),
                  )
                : LagerColors.card.resolveFrom(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? accent.color
                  : LagerColors.cardBorder.resolveFrom(context),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: selected
                    ? accent.color
                    : LagerColors.cardLip.resolveFrom(context),
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: selected
                    ? accent.color
                    : CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? accent.color
                      : CupertinoColors.label.resolveFrom(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> _prompt(
  BuildContext context, {
  required String title,
  required String initial,
  String? message,
}) async {
  final controller = TextEditingController(text: initial);
  final value = await showCupertinoDialog<String>(
    context: context,
    builder: (context) => CupertinoAlertDialog(
      title: Text(title),
      content: Column(
        children: [
          if (message != null) ...[const SizedBox(height: 4), Text(message)],
          const SizedBox(height: 12),
          CupertinoTextField(
            controller: controller,
            autofocus: true,
            onSubmitted: (text) => Navigator.pop(context, text),
          ),
        ],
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
  return value;
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async =>
    await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
