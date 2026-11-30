import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_client.dart';
import '../state/models.dart';
import '../state/providers.dart';
import '../theme/colors.dart';
import '../utils/format.dart';
import '../utils/money.dart';
import '../widgets/chunky_button.dart';
import '../widgets/common.dart';
import 'item_detail.dart';

Future<void> openItemEditor(
  BuildContext context, {
  Item? item,
  String? barcode,
}) => Navigator.of(context, rootNavigator: true).push(
  CupertinoPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => ItemEdit(item: item, barcode: barcode),
  ),
);

class _VariantDraft {
  _VariantDraft({String name = '', String sku = '', int quantity = 0})
    : name = TextEditingController(text: name),
      sku = TextEditingController(text: sku),
      quantity = TextEditingController(text: quantity == 0 ? '' : '$quantity');

  final TextEditingController name;
  final TextEditingController sku;
  final TextEditingController quantity;

  void dispose() {
    name.dispose();
    sku.dispose();
    quantity.dispose();
  }
}

class ItemEdit extends ConsumerStatefulWidget {
  const ItemEdit({super.key, this.item, this.barcode});

  final Item? item;
  final String? barcode;

  @override
  ConsumerState<ItemEdit> createState() => _ItemEditState();
}

class _ItemEditState extends ConsumerState<ItemEdit> {
  late final Item? _item = widget.item;
  late final _name = TextEditingController(text: _item?.name);
  late final _sku = TextEditingController(text: _item?.sku);
  late final _barcode = TextEditingController(
    text: _item?.barcode ?? widget.barcode,
  );
  late final _category = TextEditingController(text: _item?.category);
  late final _supplier = TextEditingController(text: _item?.supplier);
  late final _location = TextEditingController(text: _item?.location);
  late final _quantity = TextEditingController();
  late final _reorder = TextEditingController(
    text: _item == null ? '' : '${_item.reorderPoint}',
  );
  late final _cost = TextEditingController(
    text: _item == null ? '' : centsToText(_item.unitCostCents),
  );
  late final List<_VariantDraft> _variants = [
    for (final v in _item?.variants ?? const <Variant>[])
      _VariantDraft(name: v.name, sku: v.sku, quantity: v.quantity),
  ];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [
      _name,
      _sku,
      _barcode,
      _category,
      _supplier,
      _location,
      _quantity,
      _reorder,
      _cost,
    ]) {
      c.dispose();
    }
    for (final v in _variants) {
      v.dispose();
    }
    super.dispose();
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      _sku.text.trim().isNotEmpty &&
      parseCents(_cost.text) != null &&
      (_reorder.text.trim().isEmpty ||
          int.tryParse(_reorder.text.trim()) != null) &&
      (_quantity.text.trim().isEmpty ||
          int.tryParse(_quantity.text.trim()) != null);

  String? _text(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final body = <String, Object?>{
      'name': _name.text.trim(),
      'sku': _sku.text.trim(),
      'barcode': _text(_barcode),
      'category': _text(_category),
      'supplier': _text(_supplier),
      'location': _text(_location),
      'reorderPoint': int.tryParse(_reorder.text.trim()) ?? 0,
      'unitCostCents': parseCents(_cost.text) ?? 0,
      'variants': [
        for (final v in _variants)
          if (v.name.text.trim().isNotEmpty && v.sku.text.trim().isNotEmpty)
            {
              'name': v.name.text.trim(),
              'sku': v.sku.text.trim(),
              'quantity': int.tryParse(v.quantity.text.trim()) ?? 0,
            },
      ],
      if (_item == null) 'quantity': int.tryParse(_quantity.text.trim()) ?? 0,
    };
    final inventory = ref.read(inventoryProvider);
    try {
      final saved = _item == null
          ? await inventory.create(body)
          : await inventory.update(_item.id, body);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      if (_item == null) openItemDetail(navigator.context, saved.id);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String? placeholder,
    TextInputType? keyboard,
    bool mono = false,
    bool autofocus = false,
    String? prefix,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          LagerField(
            controller: controller,
            placeholder: placeholder,
            keyboardType: keyboard,
            mono: mono,
            autofocus: autofocus,
            prefix: prefix,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }

  Widget _pair(Widget a, Widget b) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: a),
      const SizedBox(width: 12),
      Expanded(child: b),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final currency = Currency.of(
      ref.watch(workspaceProvider)?.currency ?? 'EUR',
    );
    final bottom = MediaQuery.paddingOf(context).bottom;
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      navigationBar: CupertinoNavigationBar(
        middle: Text(_item == null ? 'New item' : 'Edit item'),
        border: null,
        backgroundColor: CupertinoColors.systemGroupedBackground,
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: SafeArea(
              bottom: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  _field(
                    'Name',
                    _name,
                    placeholder: 'Hex bolt M6',
                    autofocus: _item == null,
                  ),
                  _pair(
                    _field('SKU', _sku, placeholder: 'HB-M6', mono: true),
                    _field(
                      'Barcode',
                      _barcode,
                      placeholder: '4006381333931',
                      mono: true,
                    ),
                  ),
                  _pair(
                    _field('Category', _category, placeholder: 'Hardware'),
                    _field('Supplier', _supplier, placeholder: 'Würth'),
                  ),
                  _field(
                    'Location',
                    _location,
                    placeholder: 'Aisle 3, shelf B',
                  ),
                  _pair(
                    _item == null
                        ? _field(
                            'Starting stock',
                            _quantity,
                            placeholder: '0',
                            keyboard: TextInputType.number,
                          )
                        : _field(
                            'Reorder point',
                            _reorder,
                            placeholder: '0',
                            keyboard: TextInputType.number,
                          ),
                    _field(
                      'Unit cost (${currency.code})',
                      _cost,
                      placeholder: '0.00',
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ),
                  if (_item == null)
                    _field(
                      'Reorder point',
                      _reorder,
                      placeholder: '0',
                      keyboard: TextInputType.number,
                    ),
                  SectionLabel(
                    'Variants',
                    trailing: CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      onPressed: () =>
                          setState(() => _variants.add(_VariantDraft())),
                      child: const Text('Add'),
                    ),
                  ),
                  for (final (index, variant) in _variants.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: LagerField(
                              controller: variant.name,
                              placeholder: 'Name',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: LagerField(
                              controller: variant.sku,
                              placeholder: 'SKU',
                              mono: true,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: LagerField(
                              controller: variant.quantity,
                              placeholder: 'Qty',
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          CupertinoButton(
                            padding: const EdgeInsets.only(left: 6),
                            minimumSize: Size.zero,
                            onPressed: () => setState(
                              () => _variants.removeAt(index).dispose(),
                            ),
                            child: const Icon(
                              CupertinoIcons.minus_circle_fill,
                              color: LagerColors.danger,
                              semanticLabel: 'Remove variant',
                            ),
                          ),
                        ],
                      ),
                    ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: _error == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: ErrorBanner(message: _error!),
                          ),
                  ),
                ],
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
            child: ChunkyButton(
              label: _item == null ? 'Add item' : 'Save changes',
              loading: _busy,
              onPressed: _valid ? _save : null,
            ),
          ),
        ],
      ),
    );
  }
}
