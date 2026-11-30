import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_client.dart';
import '../state/models.dart';
import '../state/providers.dart';
import '../theme/colors.dart';
import '../theme/palette.dart';
import '../widgets/chunky_button.dart';
import '../widgets/common.dart';
import '../widgets/option_card.dart';

Future<void> showAdjustment(
  BuildContext context,
  Item item, {
  MovementType initial = MovementType.restock,
  int? suggested,
}) => Navigator.of(context, rootNavigator: true).push(
  CupertinoPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) =>
        AdjustmentSheet(item: item, initial: initial, suggested: suggested),
  ),
);

class AdjustmentSheet extends ConsumerStatefulWidget {
  const AdjustmentSheet({
    super.key,
    required this.item,
    this.initial = MovementType.restock,
    this.suggested,
  });

  final Item item;
  final MovementType initial;
  final int? suggested;

  @override
  ConsumerState<AdjustmentSheet> createState() => _AdjustmentSheetState();
}

class _AdjustmentSheetState extends ConsumerState<AdjustmentSheet> {
  late MovementType _type = widget.initial;
  late String _digits = widget.suggested == null ? '' : '${widget.suggested}';
  final _reason = TextEditingController();
  final _destination = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  String? _error;

  static const _operations = [
    (
      MovementType.restock,
      CupertinoIcons.arrow_down_to_line,
      LagerColors.green,
    ),
    (MovementType.sale, CupertinoIcons.cart_fill, LagerColors.blue),
    (MovementType.damage, CupertinoIcons.bandage_fill, LagerColors.danger),
    (
      MovementType.transfer,
      CupertinoIcons.arrow_right_arrow_left,
      LagerColors.purple,
    ),
    (MovementType.count, CupertinoIcons.number, LagerColors.orange),
  ];

  @override
  void dispose() {
    _reason.dispose();
    _destination.dispose();
    _focus.dispose();
    super.dispose();
  }

  int get _amount => int.tryParse(_digits) ?? 0;

  int get _result => _type.apply(widget.item.quantity, _amount);

  bool get _valid =>
      !_busy &&
      _result >= 0 &&
      (_type == MovementType.count ? _digits.isNotEmpty : _amount > 0) &&
      (_type != MovementType.transfer || _destination.text.trim().isNotEmpty);

  void _press(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      _error = null;
      if (key == 'C') {
        _digits = '';
      } else if (key == '⌫') {
        if (_digits.isNotEmpty) {
          _digits = _digits.substring(0, _digits.length - 1);
        }
      } else if (_digits.length < 6) {
        _digits = _digits == '0' ? key : '$_digits$key';
      }
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || !node.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final char = event.character;
    if (char != null && RegExp(r'^[0-9]$').hasMatch(char)) {
      _press(char);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _press('⌫');
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter && _valid) {
      _confirm();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _confirm() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(inventoryProvider)
          .adjust(
            itemId: widget.item.id,
            type: _type,
            quantity: _amount,
            reason: _reason.text,
            toLocation: _type == MovementType.transfer
                ? _destination.text
                : null,
          );
      HapticFeedback.heavyImpact();
      if (mounted) Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = LagerTheme.accentOf(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final negative = _result < 0;
    final locations = _type == MovementType.transfer
        ? ref.watch(locationsProvider).value ?? const []
        : const <String>[];

    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: CupertinoPageScaffold(
        backgroundColor: CupertinoColors.systemGroupedBackground,
        navigationBar: CupertinoNavigationBar(
          middle: const Text('Adjust stock'),
          border: null,
          backgroundColor: CupertinoColors.systemGroupedBackground,
          leading: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.pop(context),
            child: const Icon(CupertinoIcons.xmark, semanticLabel: 'Close'),
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                      children: [
                        Text(
                          widget.item.name,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: label,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              '${widget.item.quantity}',
                              style: TextStyle(
                                fontSize: 56,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1,
                                color: secondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Icon(
                                CupertinoIcons.arrow_right,
                                color: secondary,
                                size: 28,
                              ),
                            ),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 160),
                              transitionBuilder: (child, animation) =>
                                  ScaleTransition(
                                    scale: Tween(
                                      begin: 0.85,
                                      end: 1.0,
                                    ).animate(animation),
                                    child: FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    ),
                                  ),
                              child: Text(
                                '$_result',
                                key: ValueKey(_result),
                                style: TextStyle(
                                  fontSize: 56,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1,
                                  color: negative
                                      ? LagerColors.danger
                                      : accent.color,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          negative
                              ? 'Only ${widget.item.quantity} in stock'
                              : _type == MovementType.count
                              ? 'Set the counted quantity'
                              : '${_type == MovementType.restock ? '+' : '−'}$_amount ${_type.label.toLowerCase()}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            color: negative ? LagerColors.danger : secondary,
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 76,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            itemCount: _operations.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, index) {
                              final (type, icon, color) = _operations[index];
                              return SizedBox(
                                width: 152,
                                child: OptionCard(
                                  title: type.label,
                                  leading: OptionGlyph(
                                    icon: icon,
                                    color: color,
                                  ),
                                  selected: _type == type,
                                  onTap: () => setState(() {
                                    _type = type;
                                    _error = null;
                                  }),
                                ),
                              );
                            },
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: _type == MovementType.transfer
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      LagerField(
                                        controller: _destination,
                                        placeholder:
                                            'Destination, e.g. Shop floor',
                                        onChanged: (_) => setState(() {}),
                                      ),
                                      if (locations.isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            for (final location in locations)
                                              FilterChip(
                                                label: location,
                                                active:
                                                    _destination.text.trim() ==
                                                    location,
                                                onTap: () => setState(
                                                  () => _destination.text =
                                                      location,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                )
                              : const SizedBox(width: double.infinity),
                        ),
                        const SizedBox(height: 18),
                        _NumberPad(
                          display: _digits.isEmpty ? '0' : _digits,
                          onKey: _press,
                        ),
                        const SizedBox(height: 18),
                        LagerField(
                          controller: _reason,
                          placeholder: 'Reason (optional)',
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          child: _error == null
                              ? const SizedBox(width: double.infinity)
                              : Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: ErrorBanner(message: _error!),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: LagerColors.cardBorder.resolveFrom(context),
                    width: 2,
                  ),
                ),
              ),
              padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottom),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: ChunkyButton(
                    label: 'Confirm',
                    loading: _busy,
                    onPressed: _valid ? _confirm : null,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumberPad extends StatelessWidget {
  const _NumberPad({required this.display, required this.onKey});

  final String display;
  final ValueChanged<String> onKey;

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['C', '0', '⌫'],
    ];
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 10),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: LagerColors.card.resolveFrom(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: LagerColors.cardBorder.resolveFrom(context),
              width: 2,
            ),
          ),
          child: Text(
            display,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              fontFamily: LagerColors.mono,
              fontFamilyFallback: LagerColors.monoFallback,
              color: CupertinoColors.label.resolveFrom(context),
            ),
          ),
        ),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                for (final (index, key) in row.indexed) ...[
                  if (index > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _PadKey(label: key, onTap: () => onKey(key)),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _PadKey extends StatefulWidget {
  const _PadKey({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_PadKey> createState() => _PadKeyState();
}

class _PadKeyState extends State<_PadKey> {
  static const _lip = 3.0;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final offset = _down ? _lip : 0.0;
    final action = widget.label == 'C' || widget.label == '⌫';
    return Semantics(
      button: true,
      label: switch (widget.label) {
        'C' => 'Clear',
        '⌫' => 'Delete',
        _ => widget.label,
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: Padding(
          padding: EdgeInsets.only(top: offset, bottom: _lip - offset),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 70),
            curve: Curves.easeOut,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: action
                  ? CupertinoColors.systemGrey5.resolveFrom(context)
                  : LagerColors.card.resolveFrom(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: LagerColors.cardBorder.resolveFrom(context),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: LagerColors.cardLip.resolveFrom(context),
                  offset: Offset(0, _lip - offset),
                ),
              ],
            ),
            child: Text(
              widget.label,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
