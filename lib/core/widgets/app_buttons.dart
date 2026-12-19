import 'package:flutter/material.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';

enum AppButtonVariant { primary, secondary, ghost, destructive }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.variant = AppButtonVariant.primary,
    this.loading = false,
    this.expand = true,
    this.height = 54,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final AppButtonVariant variant;
  final bool loading;
  final bool expand;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final enabled = onPressed != null && !loading;
    final (background, foreground, border) = switch (variant) {
      AppButtonVariant.primary => (tokens.brandFill, tokens.onBrand, null),
      AppButtonVariant.secondary => (
        tokens.surface,
        tokens.text,
        tokens.hairline,
      ),
      AppButtonVariant.ghost => (Colors.transparent, tokens.brand, null),
      AppButtonVariant.destructive => (
        tokens.criticalSoft,
        tokens.critical,
        tokens.critical.withValues(alpha: 0.28),
      ),
    };

    final content = AnimatedOpacity(
      opacity: enabled ? 1 : 0.45,
      duration: const Duration(milliseconds: 160),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (loading)
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foreground,
              ),
            )
          else if (icon != null) ...[
            Icon(icon, size: 18, color: foreground),
            const SizedBox(width: AppSpace.xs),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.textTheme().labelLarge?.copyWith(
                color: foreground,
                letterSpacing: 0.1,
              ),
            ),
          ),
          if (trailingIcon != null && !loading) ...[
            const SizedBox(width: AppSpace.xs),
            Icon(trailingIcon, size: 18, color: foreground),
          ],
        ],
      ),
    );

    return AppPressable(
      onTap: enabled ? onPressed : null,
      enabled: enabled,
      scale: 0.975,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        height: height,
        width: expand ? double.infinity : null,
        padding: EdgeInsets.symmetric(
          horizontal: expand ? AppSpace.md : AppSpace.lg,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: variant == AppButtonVariant.primary ? null : background,
          gradient:
              variant == AppButtonVariant.primary
                  ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [tokens.brandFill, tokens.brandDeep],
                  )
                  : null,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: border == null ? null : Border.all(color: border),
          boxShadow:
              variant == AppButtonVariant.primary
                  ? [
                    BoxShadow(
                      color: tokens.shadow.withValues(alpha: 0.30),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                  : null,
        ),
        child: content,
      ),
    );
  }
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.filled = false,
    this.color,
    this.size = 44,
    this.iconSize = 20,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool filled;
  final Color? color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final foreground = color ?? (filled ? tokens.text : tokens.textSecondary);
    final button = AppPressable(
      onTap: onPressed,
      enabled: onPressed != null,
      scale: 0.94,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: filled ? tokens.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: filled ? Border.all(color: tokens.hairline) : null,
        ),
        child: Icon(icon, size: iconSize, color: foreground),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
