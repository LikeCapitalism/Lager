import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../items/item_detail.dart';
import '../items/item_edit.dart';
import '../services/api_client.dart';
import '../services/scan_service.dart';
import '../state/models.dart';
import '../state/providers.dart';
import '../theme/colors.dart';
import '../theme/palette.dart';
import '../widgets/chunky_button.dart';
import '../widgets/common.dart';
import '../widgets/option_card.dart';
import 'adjustment_sheet.dart';

Future<void> openScanner(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const ScanScreen(),
      ),
    );

sealed class _ScanState {
  const _ScanState();
}

class _Idle extends _ScanState {
  const _Idle();
}

class _Looking extends _ScanState {
  const _Looking(this.code);
  final String code;
}

class _Found extends _ScanState {
  const _Found(this.item);
  final Item item;
}

class _Missing extends _ScanState {
  const _Missing(this.code);
  final String code;
}

class _Failed extends _ScanState {
  const _Failed(this.message);
  final String message;
}

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen>
    with SingleTickerProviderStateMixin {
  final MobileScannerController? _camera = ScanService.cameraSupported
      ? MobileScannerController(
          detectionSpeed: DetectionSpeed.noDuplicates,
          formats: const [
            BarcodeFormat.ean13,
            BarcodeFormat.ean8,
            BarcodeFormat.upcA,
            BarcodeFormat.upcE,
            BarcodeFormat.code128,
            BarcodeFormat.code39,
            BarcodeFormat.qrCode,
            BarcodeFormat.dataMatrix,
          ],
        )
      : null;
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);
  _ScanState _state = const _Idle();

  @override
  void dispose() {
    _sweep.dispose();
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _lookup(String code) async {
    if (_state is! _Idle) return;
    HapticFeedback.mediumImpact();
    setState(() => _state = _Looking(code));
    try {
      final item = await ref.read(scanServiceProvider).lookup(code);
      if (!mounted) return;
      setState(() => _state = item == null ? _Missing(code) : _Found(item));
    } on ApiException catch (error) {
      if (mounted) setState(() => _state = _Failed(error.message));
    }
  }

  void _reset() => setState(() => _state = const _Idle());

  Future<void> _typeCode() async {
    final controller = TextEditingController();
    final code = await showCupertinoDialog<String>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Enter a code'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: controller,
            autofocus: true,
            placeholder: 'Barcode or SKU',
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
            child: const Text('Look up'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code != null && code.trim().isNotEmpty) {
      _reset();
      await _lookup(code.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = LagerTheme.accentOf(context);
    final camera = _camera;
    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFF000000),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (camera != null)
            MobileScanner(
              controller: camera,
              onDetect: (capture) {
                final code = capture.barcodes.firstOrNull?.rawValue;
                if (code != null) _lookup(code);
              },
              errorBuilder: (context, error) => _NoCamera(
                message:
                    error.errorCode == MobileScannerErrorCode.permissionDenied
                    ? 'Lager needs camera access to scan. Enable it in system settings, or type the code.'
                    : 'The camera is unavailable. You can still type the code.',
                onType: _typeCode,
              ),
            )
          else
            _NoCamera(
              message:
                  'This device has no supported camera. Type the code instead.',
              onType: _typeCode,
            ),
          if (camera != null)
            ValueListenableBuilder(
              valueListenable: camera,
              builder: (context, scanner, _) => scanner.error != null
                  ? const SizedBox.shrink()
                  : IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _sweep,
                        builder: (context, _) => CustomPaint(
                          painter: _ViewfinderPainter(
                            color: accent.color,
                            progress: Curves.easeInOut.transform(_sweep.value),
                            still:
                                MediaQuery.maybeDisableAnimationsOf(context) ??
                                false,
                          ),
                        ),
                      ),
                    ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _RoundButton(
                      icon: CupertinoIcons.xmark,
                      label: 'Close',
                      onTap: () => Navigator.pop(context),
                    ),
                    const Spacer(),
                    _RoundButton(
                      icon: CupertinoIcons.keyboard,
                      label: 'Type code',
                      onTap: _typeCode,
                    ),
                    if (camera != null)
                      ValueListenableBuilder(
                        valueListenable: camera,
                        builder: (context, scanner, _) =>
                            scanner.torchState == TorchState.unavailable ||
                                scanner.error != null
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(left: 10),
                                child: _RoundButton(
                                  icon: scanner.torchState == TorchState.on
                                      ? CupertinoIcons.bolt_fill
                                      : CupertinoIcons.bolt_slash_fill,
                                  label: 'Torch',
                                  onTap: camera.toggleTorch,
                                ),
                              ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedSlide(
              offset: _state is _Idle ? const Offset(0, 1.1) : Offset.zero,
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeOutCubic,
              child: _ResultSheet(
                state: _state,
                onReset: _reset,
                onAdjust: (item) async {
                  await showAdjustment(context, item);
                  _reset();
                },
                onDetail: (item) {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  openItemDetail(navigator.context, item.id);
                },
                onCreate: (code) {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  openItemEditor(navigator.context, barcode: code);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultSheet extends StatelessWidget {
  const _ResultSheet({
    required this.state,
    required this.onReset,
    required this.onAdjust,
    required this.onDetail,
    required this.onCreate,
  });

  final _ScanState state;
  final VoidCallback onReset;
  final ValueChanged<Item> onAdjust;
  final ValueChanged<Item> onDetail;
  final ValueChanged<String> onCreate;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 560),
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + bottom),
      decoration: BoxDecoration(
        color: CupertinoColors.systemGroupedBackground.resolveFrom(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(
            color: LagerColors.cardBorder.resolveFrom(context),
            width: 2,
          ),
        ),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.bottomCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: CupertinoColors.systemGrey3.resolveFrom(context),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            ...switch (state) {
              _Looking(:final code) => [
                const CupertinoActivityIndicator(radius: 14),
                const SizedBox(height: 12),
                Text(
                  'Looking up $code…',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: secondary, fontSize: 15),
                ),
                const SizedBox(height: 12),
              ],
              _Found(:final item) => [
                OptionCard(
                  title: item.name,
                  subtitle: item.sku,
                  leading: ItemThumb(
                    name: item.name,
                    imageUrl: item.imageUrl,
                    size: 44,
                  ),
                  trailing: QuantityBadge(
                    quantity: item.quantity,
                    status: item.status,
                  ),
                ),
                const SizedBox(height: 16),
                ChunkyButton(
                  label: 'Quick adjust',
                  icon: CupertinoIcons.plus_slash_minus,
                  onPressed: () => onAdjust(item),
                ),
                const SizedBox(height: 12),
                ChunkyButton(
                  label: 'View detail',
                  style: ChunkyStyle.outline,
                  onPressed: () => onDetail(item),
                ),
                ChunkyButton(
                  label: 'Scan again',
                  style: ChunkyStyle.plain,
                  onPressed: onReset,
                ),
              ],
              _Missing(:final code) => [
                OptionCard(
                  title: 'Not in Lager yet',
                  subtitle: code,
                  mono: false,
                  leading: OptionGlyph(
                    icon: CupertinoIcons.question_square_fill,
                    color: LagerColors.orange,
                  ),
                ),
                const SizedBox(height: 16),
                ChunkyButton(
                  label: 'Create new item',
                  icon: CupertinoIcons.plus,
                  onPressed: () => onCreate(code),
                ),
                ChunkyButton(
                  label: 'Scan again',
                  style: ChunkyStyle.plain,
                  onPressed: onReset,
                ),
              ],
              _Failed(:final message) => [
                ErrorBanner(message: message),
                const SizedBox(height: 12),
                ChunkyButton(
                  label: 'Try again',
                  style: ChunkyStyle.outline,
                  onPressed: onReset,
                ),
              ],
              _Idle() => [const SizedBox(height: 60)],
            },
          ],
        ),
      ),
    );
  }
}

class _NoCamera extends StatelessWidget {
  const _NoCamera({required this.message, required this.onType});

  final String message;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0B0B0D),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.camera_fill,
              color: Color(0x99FFFFFF),
              size: 56,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xCCFFFFFF),
                fontSize: 17,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 24),
            ChunkyButton(
              label: 'Type code',
              icon: CupertinoIcons.keyboard,
              onPressed: onType,
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: Color(0x66000000),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: const Color(0xFFFFFFFF), size: 22),
        ),
      ),
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  _ViewfinderPainter({
    required this.color,
    required this.progress,
    required this.still,
  });

  final Color color;
  final double progress;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final side = (size.shortestSide * 0.7).clamp(180.0, 340.0);
    final window = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.42),
      width: side,
      height: side * 0.62,
    );
    final rounded = RRect.fromRectAndRadius(window, const Radius.circular(20));
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        Path()..addRRect(rounded),
      ),
      Paint()..color = const Color(0x8C000000),
    );

    final corner = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const arm = 28.0;
    for (final (dx, dy) in [(0.0, 0.0), (1.0, 0.0), (0.0, 1.0), (1.0, 1.0)]) {
      final x = window.left + window.width * dx;
      final y = window.top + window.height * dy;
      final sx = dx == 0 ? 1.0 : -1.0;
      final sy = dy == 0 ? 1.0 : -1.0;
      canvas.drawPath(
        Path()
          ..moveTo(x, y + sy * arm)
          ..lineTo(x, y + sy * 8)
          ..quadraticBezierTo(x, y, x + sx * 8, y)
          ..lineTo(x + sx * arm, y),
        corner,
      );
    }

    final y = window.top + 12 + (window.height - 24) * (still ? 0.5 : progress);
    final line = Rect.fromLTWH(window.left + 16, y - 1.5, window.width - 32, 3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(line.inflate(6), const Radius.circular(8)),
      Paint()
        ..color = color.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(line, const Radius.circular(2)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _ViewfinderPainter old) =>
      old.progress != progress || old.color != color || old.still != still;
}
