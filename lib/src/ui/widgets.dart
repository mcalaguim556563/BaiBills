import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import 'theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 34, this.showName = true});
  final double size;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final p = BaiPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          logoAsset,
          width: size,
          height: size,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'BaiBills',
        ),
        if (showName) ...[
          const SizedBox(width: 9),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Bai',
                  style: TextStyle(color: p.wordmarkGreen),
                ),
                TextSpan(
                  text: 'Bills',
                  style: TextStyle(color: p.wordmarkBlue),
                ),
              ],
            ),
            semanticsLabel: '',
            style: TextStyle(
              fontSize: size * 0.58,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
        ],
      ],
    );
  }
}

enum MascotPose {
  celebrate('assets/brand/mascot.png'),
  pointing('assets/brand/mascot_pointing.png'),
  checklist('assets/brand/mascot_checklist.png'),
  standing('assets/brand/mascot_standing.png'),
  phone('assets/brand/mascot_phone.png'),
  thumbsUp('assets/brand/mascot_thumbsup.png');

  const MascotPose(this.asset);
  final String asset;
}

/// The BaiBills fox. Decorative, so hidden from screen readers.
class Mascot extends StatelessWidget {
  const Mascot({
    super.key,
    this.height = 120,
    this.pose = MascotPose.celebrate,
  });
  final double height;
  final MascotPose pose;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      pose.asset,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}

/// Rounded card with a soft shadow that adapts to light and dark mode.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.onTap,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = BaiPalette.of(context);
    return Material(
      color: color ?? p.surface,
      borderRadius: BorderRadius.circular(22),
      shadowColor: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: p.line.withValues(alpha: 0.7)),
          boxShadow: p.cardShadow,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Tinted status pill with optional border for clear status differentiation.
class Pill extends StatelessWidget {
  const Pill(
    this.label, {
    super.key,
    this.icon,
    this.background = mint,
    this.foreground = greenDeep,
    this.borderColor,
    this.fontSize = 12,
  });
  final String label;
  final IconData? icon;
  final Color background;
  final Color foreground;
  final Color? borderColor;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: fontSize * 0.75,
        vertical: fontSize * 0.3,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: borderColor == null ? null : Border.all(color: borderColor!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize * 1.15, color: foreground),
            SizedBox(width: fontSize * 0.35),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.bill, this.today, {super.key});
  final Bill bill;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = BaiPalette.of(context);
    final label = statusLabel(bill, today);
    return switch (dueState(bill, today)) {
      DueState.overdue => Pill(
        label,
        background: p.overdueBg,
        foreground: p.overdueFg,
        borderColor: p.overdueBorder,
      ),
      DueState.soon => Pill(
        label,
        background: p.soonBg,
        foreground: p.soonFg,
        borderColor: p.soonBorder,
      ),
      DueState.later => Pill(
        label,
        background: p.laterBg,
        foreground: p.laterFg,
        borderColor: p.laterBorder,
      ),
      DueState.paid => Pill(
        label,
        background: p.paidBg,
        foreground: p.paidFg,
        borderColor: p.paidBorder,
      ),
    };
  }
}

IconData categoryIcon(String category) => switch (category) {
  'Electricity' => Icons.bolt_rounded,
  'Water' => Icons.water_drop_outlined,
  'Internet' => Icons.wifi_rounded,
  'Rent' => Icons.home_outlined,
  _ => Icons.receipt_outlined,
};

class CategoryBadge extends StatelessWidget {
  const CategoryBadge(this.category, {super.key, this.size = 44});
  final String category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = BaiPalette.of(context);
    final (bg, fg) = switch (category) {
      'Electricity' => (p.soonBg, p.soonFg),
      'Water' => (p.laterBg, p.laterFg),
      'Internet' => (p.laterBg, p.wordmarkBlue),
      'Rent' => (p.paidBg, p.paidFg),
      _ => (p.neutralBg, p.neutralFg),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(categoryIcon(category), color: fg, size: size * 0.5),
    );
  }
}

class BillCard extends StatelessWidget {
  const BillCard({
    super.key,
    required this.bill,
    required this.today,
    required this.onTap,
    required this.onPay,
    this.showSchedule = false,
  });
  final Bill bill;
  final DateTime today;
  final VoidCallback onTap;
  final VoidCallback onPay;
  final bool showSchedule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final p = BaiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SoftCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
        child: Row(
          children: [
            CategoryBadge(bill.category),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bill.name,
                    style: theme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 7),
                  StatusPill(bill, today),
                  if (showSchedule) ...[
                    const SizedBox(height: 7),
                    Text(
                      '${bill.repeatMonthly ? 'Monthly' : 'One-time'} · '
                      '${bill.reminderEnabled ? '${bill.reminderDays == 0 ? 'Same day' : '${bill.reminderDays}d before'}, ${timeLabel(bill.reminderMinutes)}' : 'No reminder'}',
                      style: theme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      peso(bill.amountCentavos),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: p.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                if (!bill.isPaid)
                  FilledButton(
                    onPressed: onPay,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.green,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(64, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                        fontFamily: fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Paid'),
                  )
                else
                  Text(fullDate(bill.dueDate), style: theme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.mascot = false,
    this.mascotPose = MascotPose.celebrate,
  });
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  final bool mascot;
  final MascotPose mascotPose;

  @override
  Widget build(BuildContext context) {
    final p = BaiPalette.of(context);
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        children: [
          if (mascot)
            Mascot(height: 110, pose: mascotPose)
          else
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: p.mint, shape: BoxShape.circle),
              child: Icon(icon, color: p.greenDeep),
            ),
          const SizedBox(height: 14),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = BaiPalette.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: p.surface,
        foregroundColor: p.green,
        fixedSize: const Size(44, 44),
        side: BorderSide(color: p.line),
      ),
      icon: Icon(icon, size: 21),
    );
  }
}

/// Quick light/dark toggle button that preserves user preference.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController>();
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    return CircleIconButton(
      icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
      tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
      onPressed: () => controller.toggle(brightness),
    );
  }
}

void showMessage(
  BuildContext context,
  String message, {
  SnackBarAction? action,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
}
