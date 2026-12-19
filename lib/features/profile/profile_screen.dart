import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:traccar_manager/config/app_config.dart';
import 'package:traccar_manager/core/models/support_channel.dart';
import 'package:traccar_manager/core/models/user_profile.dart';
import 'package:traccar_manager/core/routes/app_page_route.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/services/alerts_badge_service.dart';
import 'package:traccar_manager/core/services/push_notification_service.dart';
import 'package:traccar_manager/core/services/session_user_store.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';
import 'package:traccar_manager/core/services/traccar_socket_service.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/theme/theme_controller.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';
import 'package:traccar_manager/core/widgets/app_ui.dart';
import 'package:traccar_manager/core/widgets/user_avatar.dart';
import 'package:traccar_manager/features/auth/login_screen.dart';
import 'package:traccar_manager/features/profile/edit_profile_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.showBack = false});

  /// Exibe o botão de voltar quando a tela é aberta pelo avatar do Painel,
  /// em vez de ser uma aba fixa.
  final bool showBack;

  Future<void> _launch(BuildContext context, Uri uri) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        _snack(context, 'Não foi possível abrir o aplicativo.');
      }
    } catch (_) {
      if (context.mounted) {
        _snack(context, 'Não foi possível abrir o aplicativo.');
      }
    }
  }

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  SupportChannel? _pickChannel(
    List<SupportChannel> channels,
    List<String> types,
  ) {
    for (final type in types) {
      for (final channel in channels) {
        if (channel.type == type) return channel;
      }
    }
    return null;
  }

  IconData _channelIcon(String type) {
    return switch (type) {
      'whatsapp' => Icons.chat_bubble_outline_rounded,
      'phone' => Icons.phone_in_talk_outlined,
      'email' => Icons.email_outlined,
      'website' => Icons.language_rounded,
      _ => Icons.open_in_new_rounded,
    };
  }

  Future<void> _openChannel(
    BuildContext context,
    SupportChannel channel,
  ) async {
    final target = channel.actionTarget.trim();
    if (target.isEmpty) {
      _snack(context, 'Canal de atendimento não configurado.');
      return;
    }
    switch (channel.type) {
      case 'whatsapp':
        final phone = target.replaceAll(RegExp(r'[^0-9]'), '');
        if (phone.isEmpty) {
          _snack(context, 'WhatsApp de suporte não configurado.');
          return;
        }
        final message = Uri.encodeComponent(AppConfig.whatsappMessage);
        await _launch(context, Uri.parse('https://wa.me/$phone?text=$message'));
      case 'phone':
        final phone = target.replaceAll(RegExp(r'[^0-9]'), '');
        if (phone.isEmpty) {
          _snack(context, 'Telefone de suporte não configurado.');
          return;
        }
        await _launch(context, Uri.parse('tel:$phone'));
      case 'email':
        await _launch(
          context,
          Uri(
            scheme: 'mailto',
            path: target,
            query: 'subject=Suporte ${AppConfig.appName}',
          ),
        );
      case 'website':
      case 'link':
        final url = target.startsWith('http') ? target : 'https://$target';
        await _launch(context, Uri.parse(url));
      default:
        if (target.startsWith('http')) {
          await _launch(context, Uri.parse(target));
        } else {
          _snack(context, 'Canal de atendimento não configurado.');
        }
    }
  }

  Future<void> _logout(BuildContext context) async {
    final tokens = AppTokens.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Sair da conta?'),
            content: const Text(
              'A sessão atual será encerrada. O acesso por biometria salvo neste '
              'aparelho também será removido.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: tokens.critical,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Sair'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;

    await TraccarSocketService().disconnect();
    await PushNotificationService.instance.unregister();
    await AlertsBadgeService.instance.reset();
    await TraccarApiService().logout();
    SessionUserStore.instance.clear();
    try {
      const storage = FlutterSecureStorage();
      await storage.delete(key: 'biometric.email');
      await storage.delete(key: 'biometric.password');
      await storage.delete(key: 'biometric.server');
    } catch (_) {}
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final channels =
        AppConfig.supportChannels
            .where(
              (channel) => channel.enabled && channel.value.trim().isNotEmpty,
            )
            .toList();
    final phone = _pickChannel(channels, const ['phone', 'whatsapp']);
    return Scaffold(
      backgroundColor: tokens.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.xs,
            AppSpace.lg,
            AppSpace.xxl,
          ),
          children: [
            AppHeader(
              eyebrow: 'CONTA E SUPORTE',
              title: 'Perfil',
              meta:
                  '${AppConfig.supportHours} · ${phone?.value ?? AppConfig.companyName}',
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              leading: showBack ? const AppBackButton() : null,
            ),
            const _ProfileCard(),
            const SizedBox(height: AppSpace.xl),
            _buildSupportHero(context, tokens, channels),
            if (channels.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xl),
              const SectionHeader(title: 'Canais de atendimento'),
              AppSurface(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (var i = 0; i < channels.length; i++) ...[
                      if (i > 0) _channelDivider(tokens),
                      _channelRow(context, tokens, channel: channels[i]),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpace.xl),
            const SectionHeader(title: 'Sessão'),
            AppSurface(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.md,
                vertical: 4,
              ),
              child: Column(
                children: [
                  ValueListenableBuilder<SocketStatus>(
                    valueListenable: TraccarSocketService().status,
                    builder: (context, status, _) {
                      final (label, color) = switch (status) {
                        SocketStatus.connected => ('Conectado', tokens.moving),
                        SocketStatus.connecting || SocketStatus.reconnecting =>
                          ('Reconectando', tokens.warning),
                        SocketStatus.error => ('Erro', tokens.critical),
                        SocketStatus.disconnected => (
                          'Desconectado',
                          tokens.textSecondary,
                        ),
                      };
                      return _infoRow(
                        tokens,
                        icon: Icons.bolt_rounded,
                        label: 'Tempo real',
                        value: label,
                        valueColor: color,
                      );
                    },
                  ),
                  _rowDivider(tokens),
                  _infoRow(
                    tokens,
                    icon: Icons.info_outline_rounded,
                    label: 'Versão',
                    value:
                        '${AppConfig.versionName} (${AppConfig.versionCode})',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xl),
            const SectionHeader(title: 'Aparência'),
            _buildAppearance(context, tokens),
            if (AppConfig.termsUrl.isNotEmpty ||
                AppConfig.privacyUrl.isNotEmpty ||
                AppConfig.accountDeletionUrl.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xl),
              const SectionHeader(title: 'Privacidade e termos'),
              AppSurface(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    if (AppConfig.privacyUrl.isNotEmpty)
                      _linkRow(
                        tokens,
                        icon: Icons.privacy_tip_outlined,
                        label: 'Política de privacidade',
                        onTap:
                            () => _launch(
                              context,
                              Uri.parse(AppConfig.privacyUrl),
                            ),
                      ),
                    if (AppConfig.privacyUrl.isNotEmpty &&
                        AppConfig.termsUrl.isNotEmpty)
                      _rowDivider(tokens),
                    if (AppConfig.termsUrl.isNotEmpty)
                      _linkRow(
                        tokens,
                        icon: Icons.description_outlined,
                        label: 'Termos de uso',
                        onTap:
                            () =>
                                _launch(context, Uri.parse(AppConfig.termsUrl)),
                      ),
                    if (AppConfig.accountDeletionUrl.isNotEmpty &&
                        (AppConfig.privacyUrl.isNotEmpty ||
                            AppConfig.termsUrl.isNotEmpty))
                      _rowDivider(tokens),
                    if (AppConfig.accountDeletionUrl.isNotEmpty)
                      _linkRow(
                        tokens,
                        icon: Icons.delete_outline_rounded,
                        label: 'Exclusão de conta e dados',
                        onTap:
                            () => _launch(
                              context,
                              Uri.parse(AppConfig.accountDeletionUrl),
                            ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpace.xl),
            AppButton(
              label: 'Sair da conta',
              icon: Icons.logout_rounded,
              variant: AppButtonVariant.destructive,
              onPressed: () => _logout(context),
            ),
            const SizedBox(height: AppSpace.lg),
            Text(
              '${AppConfig.companyName}\n${AppConfig.website}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textTertiary,
                fontSize: 10,
                height: 1.5,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'Caricaturas: Avataaars, por Pablo Stanley, via DiceBear · CC BY 4.0',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppType.sans,
                fontSize: 9,
                height: 1.4,
                color: tokens.textTertiary.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _setTheme(ThemeMode mode) {
    AppHaptics.select();
    unawaited(AppThemeController.instance.setMode(mode));
  }

  Widget _buildAppearance(BuildContext context, AppTokens tokens) {
    final mode = AppThemeController.instance.mode;
    return AppSurface(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.md,
        AppSpace.sm,
        AppSpace.md,
        AppSpace.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tokens.brandSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.palette_outlined,
                  size: 18,
                  color: tokens.brand,
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tema do app',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Cockpit escuro ou leitura clara para o dia.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              AppChip(
                label: 'Escuro',
                icon: Icons.dark_mode_outlined,
                selected: mode == ThemeMode.dark,
                onTap: () => _setTheme(ThemeMode.dark),
              ),
              AppChip(
                label: 'Claro',
                icon: Icons.light_mode_outlined,
                selected: mode == ThemeMode.light,
                onTap: () => _setTheme(ThemeMode.light),
              ),
              AppChip(
                label: 'Sistema',
                icon: Icons.brightness_auto_outlined,
                selected: mode == ThemeMode.system,
                onTap: () => _setTheme(ThemeMode.system),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSupportHero(
    BuildContext context,
    AppTokens tokens,
    List<SupportChannel> channels,
  ) {
    return AppSurface(
      raised: true,
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: tokens.brandSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.support_agent_rounded,
                  size: 23,
                  color: tokens.brand,
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fale com a gente',
                      style: TextStyle(
                        fontFamily: AppType.serif,
                        fontSize: 24,
                        height: 1.15,
                        color: tokens.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppConfig.companyName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            'Atendimento ${AppConfig.supportHours}, com suporte técnico e '
            'acompanhamento de rastreadores para sua frota.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: tokens.textSecondary,
              height: 1.45,
            ),
          ),
          if (channels.isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            Builder(
              builder: (context) {
                final primary = _pickChannel(channels, const [
                  'whatsapp',
                  'phone',
                  'email',
                  'website',
                ]);
                final secondary = _pickChannel(
                  channels.where((c) => c != primary).toList(),
                  const ['phone', 'email', 'website', 'whatsapp'],
                );
                if (primary == null) return const SizedBox.shrink();
                final primaryLabel = switch (primary.type) {
                  'whatsapp' => 'Falar no WhatsApp',
                  'phone' => 'Ligar agora',
                  'email' => 'Enviar e-mail',
                  _ => 'Abrir ${primary.label}',
                };
                final secondaryLabel = switch (secondary?.type) {
                  'phone' => 'Ligar para ${secondary!.value}',
                  'email' => 'Enviar e-mail',
                  'website' => 'Abrir site',
                  'whatsapp' => 'Falar no WhatsApp',
                  _ => null,
                };
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppButton(
                      label: primaryLabel,
                      icon: _channelIcon(primary.type),
                      height: 50,
                      onPressed: () => _openChannel(context, primary),
                    ),
                    if (secondary != null && secondaryLabel != null) ...[
                      const SizedBox(height: AppSpace.xs),
                      AppButton(
                        label: secondaryLabel,
                        icon: _channelIcon(secondary.type),
                        variant: AppButtonVariant.secondary,
                        height: 48,
                        onPressed: () => _openChannel(context, secondary),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _channelRow(
    BuildContext context,
    AppTokens tokens, {
    required SupportChannel channel,
  }) {
    final icon = _channelIcon(channel.type);
    return AppPressable(
      onTap: () => _openChannel(context, channel),
      haptic: false,
      scale: 0.995,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: 11,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: tokens.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: tokens.textSecondary),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    channel.label,
                    style: TextStyle(
                      fontFamily: AppType.sans,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: tokens.text,
                    ),
                  ),
                  Text(
                    channel.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppType.sans,
                      fontSize: 11,
                      color: tokens.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: tokens.textTertiary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(
    AppTokens tokens, {
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Icon(icon, size: 15, color: tokens.textTertiary),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: AppType.sans,
                fontSize: 12,
                color: tokens.textSecondary,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontFamily: AppType.sans,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: valueColor ?? tokens.text,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _linkRow(
    AppTokens tokens, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return AppPressable(
      onTap: onTap,
      haptic: false,
      scale: 0.995,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: 14,
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: tokens.textTertiary),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 14,
                  color: tokens.text,
                ),
              ),
            ),
            Icon(
              Icons.open_in_new_rounded,
              size: 14,
              color: tokens.textTertiary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _rowDivider(AppTokens tokens) =>
      Divider(height: 1, color: tokens.hairline);

  Widget _channelDivider(AppTokens tokens) => Divider(
    height: 1,
    indent: AppSpace.md + 34 + AppSpace.sm,
    color: tokens.hairline,
  );
}

class _ProfileCard extends StatefulWidget {
  const _ProfileCard();

  @override
  State<_ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends State<_ProfileCard> {
  @override
  void initState() {
    super.initState();
    unawaited(SessionUserStore.instance.ensureLoaded());
  }

  @override
  Widget build(BuildContext context) {
    final store = SessionUserStore.instance;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final profile = store.profile;
        if (profile == null && store.loading) {
          return const _ProfileSkeleton();
        }
        if (profile == null) {
          return _ProfileError(
            message: store.error ?? 'Não foi possível carregar seu perfil.',
            onRetry: () => unawaited(store.load()),
          );
        }
        return _ProfileSummary(profile: profile);
      },
    );
  }
}

class _ProfileSummary extends StatelessWidget {
  const _ProfileSummary({required this.profile});

  final UserProfile profile;

  void _edit(BuildContext context) {
    Navigator.of(context).push(
      AppPageRoute<void>(builder: (_) => EditProfileScreen(profile: profile)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final editable = !profile.readonly;

    return AppSurface(
      raised: true,
      padding: const EdgeInsets.all(AppSpace.md),
      onTap: editable ? () => _edit(context) : null,
      pressScale: 0.99,
      child: Row(
        children: [
          UserAvatar(
            name: profile.displayName,
            avatarId: profile.avatarId,
            size: 64,
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 3),
                Text(
                  profile.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppType.sans,
                    fontSize: 12,
                    height: 1.2,
                    color: tokens.textSecondary,
                  ),
                ),
                if (profile.phone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    profile.phone,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppType.sans,
                      fontSize: 11.5,
                      height: 1.2,
                      color: tokens.textTertiary,
                    ),
                  ),
                ],
                if (!editable) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Conta somente leitura',
                    style: TextStyle(
                      fontFamily: AppType.sans,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.warning,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: editable ? tokens.brandSoft : tokens.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: editable ? tokens.brandDeep : tokens.hairline,
              ),
            ),
            child: Icon(
              editable ? Icons.edit_outlined : Icons.lock_outline_rounded,
              size: 17,
              color: editable ? tokens.brand : tokens.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      raised: true,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Row(
        children: [
          const AppSkeleton(width: 64, height: 64, radius: AppRadius.pill),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                AppSkeleton(width: 150, height: 16),
                SizedBox(height: 8),
                AppSkeleton(width: 210, height: 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return AppSurface(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Row(
        children: [
          Icon(Icons.cloud_off_outlined, size: 20, color: tokens.critical),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: AppType.sans,
                fontSize: 12,
                height: 1.35,
                color: tokens.textSecondary,
              ),
            ),
          ),
          AppPressable(
            onTap: onRetry,
            haptic: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                'Tentar',
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: tokens.brand,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
