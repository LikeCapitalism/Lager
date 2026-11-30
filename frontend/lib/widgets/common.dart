import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../theme/colors.dart';
import '../theme/palette.dart';

class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.color, this.onTap});

  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: onTap == null ? color.withValues(alpha: 0.14) : color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: onTap == null ? color : onColor(color),
          fontSize: 13,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    if (onTap == null) return pill;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap!();
      },
      child: pill,
    );
  }
}

class FilterChip extends StatelessWidget {
  const FilterChip({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = LagerTheme.accentOf(context);
    return Semantics(
      button: true,
      selected: active,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? accent.color
                : LagerColors.card.resolveFrom(context),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active
                  ? accent.color
                  : LagerColors.cardBorder.resolveFrom(context),
              width: 2,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: active
                  ? accent.on
                  : CupertinoColors.label.resolveFrom(context),
            ),
          ),
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class LagerField extends StatelessWidget {
  const LagerField({
    super.key,
    required this.controller,
    this.placeholder,
    this.autofocus = false,
    this.keyboardType,
    this.obscure = false,
    this.onChanged,
    this.onSubmitted,
    this.autofillHints,
    this.textInputAction,
    this.prefix,
    this.mono = false,
  });

  final TextEditingController controller;
  final String? placeholder;
  final bool autofocus;
  final TextInputType? keyboardType;
  final bool obscure;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final String? prefix;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return CupertinoTextField(
      controller: controller,
      autofocus: autofocus,
      placeholder: placeholder,
      keyboardType: keyboardType,
      obscureText: obscure,
      autocorrect: !obscure && keyboardType != TextInputType.emailAddress,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      autofillHints: autofillHints,
      textInputAction: textInputAction,
      prefix: prefix == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Text(
                prefix!,
                style: TextStyle(
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  fontSize: 17,
                ),
              ),
            ),
      padding: EdgeInsets.fromLTRB(prefix == null ? 14 : 4, 16, 14, 16),
      style: TextStyle(
        fontSize: 17,
        color: CupertinoColors.label.resolveFrom(context),
        fontFamily: mono ? LagerColors.mono : null,
        fontFamilyFallback: mono ? LagerColors.monoFallback : null,
      ),
      decoration: BoxDecoration(
        color: CupertinoColors.secondarySystemBackground.resolveFrom(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: LagerColors.cardBorder.resolveFrom(context),
          width: 2,
        ),
      ),
    );
  }
}

class AccentGrid extends StatelessWidget {
  const AccentGrid({super.key, required this.current, required this.onPick});

  final String current;
  final ValueChanged<LagerAccent> onPick;

  @override
  Widget build(BuildContext context) {
    final brightness = CupertinoTheme.brightnessOf(context);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 18,
      runSpacing: 18,
      children: [
        for (final accent in LagerAccent.palette(brightness))
          Semantics(
            button: true,
            selected: accent.name == current,
            label: accent.name,
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onPick(accent);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                width: 64,
                height: 64,
                padding: EdgeInsets.all(accent.name == current ? 5 : 0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: accent.name == current
                        ? accent.color
                        : const Color(0x00000000),
                    width: 3,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: accent.color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: accent.lip, offset: const Offset(0, 3)),
                    ],
                  ),
                  child: accent.name == current
                      ? Icon(CupertinoIcons.checkmark_alt, color: accent.on)
                      : null,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class QuantityBadge extends StatelessWidget {
  const QuantityBadge({
    super.key,
    required this.quantity,
    required this.status,
  });

  final int quantity;
  final String status;

  static Color colorFor(String status) => switch (status) {
    'out' => LagerColors.danger,
    'low' => LagerColors.warning,
    _ => LagerColors.success,
  };

  @override
  Widget build(BuildContext context) {
    final color = colorFor(status);
    return Container(
      constraints: const BoxConstraints(minWidth: 44),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$quantity',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontSize: 16,
          fontWeight: FontWeight.w800,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class DeltaBadge extends StatelessWidget {
  const DeltaBadge({super.key, required this.delta});

  final int delta;

  @override
  Widget build(BuildContext context) {
    final color = delta > 0
        ? LagerColors.success
        : delta < 0
        ? LagerColors.danger
        : CupertinoColors.systemGrey.resolveFrom(context);
    return Pill(label: delta > 0 ? '+$delta' : '$delta', color: color);
  }
}

class ItemThumb extends StatelessWidget {
  const ItemThumb({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 48,
  });

  final String name;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint =
        LagerColors.spectrum[name.hashCode.abs() % LagerColors.spectrum.length];
    final initials = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    final url = imageUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        color: tint.withValues(alpha: 0.16),
        alignment: Alignment.center,
        child: url == null
            ? Text(
                initials,
                style: TextStyle(
                  color: tint,
                  fontWeight: FontWeight.w800,
                  fontSize: size * 0.36,
                ),
              )
            : Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (context, _, _) => Icon(
                  CupertinoIcons.cube_box_fill,
                  color: tint,
                  size: size * 0.5,
                ),
              ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.color,
  });

  final IconData icon;
  final String title;
  final String body;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? LagerTheme.accentOf(context).color;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1),
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 60, color: tint),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: CupertinoColors.label.resolveFrom(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.3,
              color: CupertinoColors.secondaryLabel.resolveFrom(context),
            ),
          ),
        ],
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LagerColors.danger.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: LagerColors.danger.withValues(alpha: 0.4),
          width: 2,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            CupertinoIcons.exclamationmark_triangle_fill,
            color: LagerColors.danger,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 15,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ),
          if (onRetry != null)
            CupertinoButton(
              padding: const EdgeInsets.only(left: 8),
              minimumSize: Size.zero,
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }
}
