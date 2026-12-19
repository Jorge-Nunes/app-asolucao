import 'package:flutter/material.dart';
import 'package:traccar_manager/core/models/user_profile.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/theme/avatar_catalog.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';

/// Avatar do usuário: caricatura escolhida ou iniciais como fallback.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.avatarId,
    this.size = 44,
    this.onTap,
    this.semanticLabel,
  });

  final String name;
  final String? avatarId;
  final double size;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final asset = AvatarCatalog.assetFor(avatarId);
    final borderWidth = (size * 0.032).clamp(1.2, 2.4);
    final innerSize = size - borderWidth * 2 - 2;

    final fallback = _InitialsAvatar(
      initials: UserProfile.initialsFor(name),
      size: innerSize,
      tokens: tokens,
    );

    final content = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: EdgeInsets.all(borderWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tokens.surface,
        border: Border.all(
          color: tokens.brand.withValues(alpha: 0.45),
          width: borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: tokens.brand.withValues(alpha: 0.08),
            blurRadius: size * 0.35,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ClipOval(
        child:
            asset == null
                ? fallback
                : Image.asset(
                  asset,
                  width: innerSize,
                  height: innerSize,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => fallback,
                ),
      ),
    );

    if (onTap == null) {
      return Semantics(
        label: semanticLabel ?? 'Avatar de $name',
        image: true,
        child: content,
      );
    }
    return AppPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      scale: 0.94,
      semanticLabel: semanticLabel ?? 'Abrir perfil',
      child: content,
    );
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({
    required this.initials,
    required this.size,
    required this.tokens,
  });

  final String initials;
  final double size;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tokens.brandFill, tokens.brandDeep],
        ),
      ),
      child:
          initials.isEmpty
              ? Icon(
                Icons.person_outline_rounded,
                size: size * 0.46,
                color: tokens.onBrand,
              )
              : Text(
                initials,
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: size * 0.34,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: tokens.onBrand,
                ),
              ),
    );
  }
}
