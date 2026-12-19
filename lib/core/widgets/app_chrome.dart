import 'package:flutter/material.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';

class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.meta,
    this.eyebrow,
    this.leading,
    this.actions = const [],
    this.padding = const EdgeInsets.fromLTRB(
      AppSpace.screen,
      AppSpace.xs,
      AppSpace.sm,
      AppSpace.sm,
    ),
  });

  final String title;
  final String? meta;
  final String? eyebrow;
  final Widget? leading;
  final List<Widget> actions;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: AppSpace.xs),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      eyebrow!,
                      style: AppType.eyebrow.copyWith(
                        color: tokens.brand,
                        fontSize: 10,
                        letterSpacing: 1.3,
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                    ),
                  ],
                ),
                if (meta != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      meta!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(width: AppSpace.xs),
            Row(mainAxisSize: MainAxisSize.min, children: actions),
          ],
        ],
      ),
    );
  }
}

class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.onPressed, this.filled = true});

  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return AppIconButton(
      icon: Icons.arrow_back_ios_new_rounded,
      iconSize: 17,
      filled: filled,
      tooltip: 'Voltar',
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    );
  }
}

/// Painel translúcido (sem blur pesado) para overlays do mapa.
class AppGlass extends StatelessWidget {
  const AppGlass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.sm),
    this.radius = AppRadius.lg,
    this.borderColor,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? borderColor;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tokens.overlay,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? tokens.hairline),
        boxShadow:
            shadow
                ? [
                  BoxShadow(
                    color: tokens.shadow,
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ]
                : null,
      ),
      child: child,
    );
  }
}

class AppSheetHandle extends StatelessWidget {
  const AppSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: AppSpace.sm),
        decoration: BoxDecoration(
          color: tokens.hairline,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}
