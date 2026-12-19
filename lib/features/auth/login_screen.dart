import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:traccar_manager/config/app_config.dart';
import 'package:traccar_manager/core/models/support_channel.dart';
import 'package:traccar_manager/core/services/push_notification_service.dart';
import 'package:traccar_manager/core/services/session_user_store.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';
import 'package:traccar_manager/core/services/traccar_socket_service.dart';
import 'package:traccar_manager/core/theme/app_theme.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/theme_controller.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/brand_backdrop.dart';
import 'package:traccar_manager/core/widgets/app_entrance.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';
import 'package:traccar_manager/features/dashboard/main_navigation_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _prefEmail = 'login.email';
  static const _prefRemember = 'login.remember';
  static const _bioEmail = 'biometric.email';
  static const _bioPassword = 'biometric.password';

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _secureStorage = const FlutterSecureStorage();
  final _localAuth = LocalAuthentication();

  bool _loading = false;
  bool _remember = true;
  bool _obscurePassword = true;
  bool _biometricAvailable = false;
  bool _biometricSaved = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _restorePreferences();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _restorePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedEmail = prefs.getString(_prefEmail);
    final remember = prefs.getBool(_prefRemember) ?? true;
    await prefs.remove('login.server');

    var bioSaved = false;
    try {
      final bioEmail = await _secureStorage.read(key: _bioEmail);
      final bioPassword = await _secureStorage.read(key: _bioPassword);
      bioSaved = bioEmail != null && bioPassword != null;
      await _secureStorage.delete(key: 'biometric.server');
    } catch (_) {}

    var available = false;
    try {
      available =
          await _localAuth.isDeviceSupported() &&
          await _localAuth.canCheckBiometrics;
    } catch (_) {}

    String? bioEmail;
    if (bioSaved) {
      try {
        bioEmail = await _secureStorage.read(key: _bioEmail);
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _remember = remember;
      _biometricSaved = bioSaved;
      _biometricAvailable = available;
      if ((savedEmail ?? bioEmail) != null) {
        _emailController.text = savedEmail ?? bioEmail!;
      }
    });
  }

  Future<void> _handleLogin() async {
    if (_loading) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    final api = TraccarApiService();

    try {
      await api.login(_emailController.text.trim(), _passwordController.text);

      if (!mounted) return;
      await _persistPreferences();
      if (AppConfig.enableBiometrics &&
          _biometricAvailable &&
          !_biometricSaved) {
        final enable = await _askEnableBiometrics();
        if (enable == true) {
          await _persistBiometrics();
        }
      }
      if (!mounted) return;
      await _enterApplication();
    } on TraccarApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = error.message;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = 'Não foi possível concluir o login: ${error.message}';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = 'Erro inesperado ao entrar: $error';
      });
    }
  }

  Future<void> _persistPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefRemember, _remember);
    if (_remember) {
      await prefs.setString(_prefEmail, _emailController.text.trim());
    } else {
      await prefs.remove(_prefEmail);
    }
  }

  Future<void> _persistBiometrics() async {
    try {
      await _secureStorage.write(
        key: _bioEmail,
        value: _emailController.text.trim(),
      );
      await _secureStorage.write(
        key: _bioPassword,
        value: _passwordController.text,
      );
      if (mounted) {
        setState(() => _biometricSaved = true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage =
              'Não foi possível salvar o acesso por biometria neste aparelho.';
        });
      }
    }
  }

  Future<bool?> _askEnableBiometrics() {
    return showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.fingerprint, color: AppTokens.of(ctx).brand),
                const SizedBox(width: 10),
                const Expanded(child: Text('Acesso rápido')),
              ],
            ),
            content: const Text(
              'Deseja entrar nas próximas vezes usando a biometria do aparelho? '
              'Sua senha fica protegida no armazenamento seguro do celular.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Agora não'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Ativar'),
              ),
            ],
          ),
    );
  }

  Future<void> _loginWithBiometrics() async {
    if (_loading) return;
    try {
      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Confirme sua identidade para acessar a frota',
        biometricOnly: true,
        sensitiveTransaction: true,
        persistAcrossBackgrounding: true,
      );
      if (!authenticated || !mounted) return;

      final email = await _secureStorage.read(key: _bioEmail);
      final password = await _secureStorage.read(key: _bioPassword);
      if (email == null || password == null) {
        setState(() {
          _errorMessage =
              'Acesso biométrico não configurado. Entre manualmente.';
        });
        return;
      }
      _emailController.text = email;
      _passwordController.text = password;
      await _handleLogin();
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Biometria indisponível: ${error.message ?? error.code}';
      });
    }
  }

  Future<void> _enterApplication() async {
    setState(() => _loading = false);
    SessionUserStore.instance.clear();
    TraccarSocketService().connect();
    unawaited(PushNotificationService.instance.syncToken());
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
    );
  }

  Future<void> _openSupport() async {
    final tokens = AppTokens.of(context);
    final channels =
        AppConfig.supportChannels
            .where(
              (channel) => channel.enabled && channel.value.trim().isNotEmpty,
            )
            .toList();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: tokens.raised,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder:
          (ctx) => SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Precisa de ajuda?',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'A recuperação de senha é feita no portal Traccar da sua '
                    'operação. Fale com a central da ${AppConfig.appName}.',
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  if (channels.isEmpty)
                    Text(
                      'Canais de atendimento não configurados para esta marca.',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    )
                  else
                    for (final channel in channels) ...[
                      OutlinedButton.icon(
                        onPressed: () => _launchSupportChannel(channel),
                        icon: Icon(_supportIcon(channel.type), size: 18),
                        label: Text(
                          channel.value.trim().isEmpty ||
                                  channel.value.trim() == channel.label
                              ? channel.label
                              : '${channel.label} · ${channel.value.trim()}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
          ),
    );
  }

  IconData _supportIcon(String type) {
    return switch (type) {
      'whatsapp' => Icons.chat_bubble_outline_rounded,
      'phone' => Icons.phone_outlined,
      'email' => Icons.email_outlined,
      'website' => Icons.language_rounded,
      _ => Icons.open_in_new_rounded,
    };
  }

  Future<void> _launchSupportChannel(SupportChannel channel) async {
    final target = channel.actionTarget.trim();
    if (target.isEmpty) return;
    switch (channel.type) {
      case 'whatsapp':
        final phone = target.replaceAll(RegExp(r'[^0-9]'), '');
        if (phone.isEmpty) return;
        final message = Uri.encodeComponent(AppConfig.whatsappMessage);
        await _launch(Uri.parse('https://wa.me/$phone?text=$message'));
      case 'phone':
        final phone = target.replaceAll(RegExp(r'[^0-9]'), '');
        if (phone.isEmpty) return;
        await _launch(Uri.parse('tel:$phone'));
      case 'email':
        await _launch(
          Uri(
            scheme: 'mailto',
            path: target,
            query: 'subject=Suporte ${AppConfig.appName}',
          ),
        );
      case 'website':
      case 'link':
        final url = target.startsWith('http') ? target : 'https://$target';
        await _launch(Uri.parse(url));
    }
  }

  Future<void> _launch(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o aplicativo.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.background,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.overlayStyle(tokens),
        child: Stack(
          children: [
            const BrandBackdrop(),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    AppSpace.sm,
                    AppSpace.lg,
                    AppSpace.xl,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppEntrance(
                            index: 0,
                            offset: 10,
                            child: _buildBrandHeader(),
                          ),
                          const SizedBox(height: AppSpace.xxl),
                          AppEntrance(
                            index: 1,
                            offset: 16,
                            child: _buildFormCard(),
                          ),
                          const SizedBox(height: AppSpace.xl),
                          AppEntrance(
                            index: 2,
                            offset: 8,
                            child: _buildFooter(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6, right: 10),
                  child: AppIconButton(
                    icon:
                        tokens.isLight
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                    tooltip:
                        tokens.isLight ? 'Usar modo escuro' : 'Usar modo claro',
                    filled: true,
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      unawaited(
                        AppThemeController.instance.setMode(
                          tokens.isLight ? ThemeMode.dark : ThemeMode.light,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBrandHeader() {
    final tokens = AppTokens.of(context);
    return Column(
      children: [
        Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: tokens.brand.withValues(alpha: 0.03),
            border: Border.all(color: tokens.brand.withValues(alpha: 0.10)),
            boxShadow: [
              BoxShadow(
                color: tokens.brand.withValues(alpha: 0.04),
                blurRadius: 48,
                spreadRadius: 6,
              ),
            ],
          ),
          child: Center(
            child: Image.asset(
              AppConfig.logoAsset,
              height: 60,
              fit: BoxFit.contain,
              errorBuilder:
                  (_, _, _) => Icon(
                    Icons.gps_fixed_rounded,
                    size: 42,
                    color: tokens.brand,
                  ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Text(
          AppConfig.appName,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.displayMedium?.copyWith(fontSize: 36),
        ),
        const SizedBox(height: AppSpace.xs),
        Text(
          'Travas, Rastreamento e Gestão de frotas em tempo real',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: tokens.textSecondary),
        ),
      ],
    );
  }

  Widget _buildFormCard() {
    final tokens = AppTokens.of(context);
    return AppSurface(
      raised: true,
      radius: AppRadius.xl,
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_errorMessage != null) ...[
            _errorPanel(_errorMessage!),
            const SizedBox(height: AppSpace.md),
          ],
          _fieldLabel('E-mail ou usuário'),
          const SizedBox(height: 6),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            style: Theme.of(context).textTheme.bodyLarge,
            cursorColor: tokens.brand,
            decoration: const InputDecoration(
              hintText: 'voce@empresa.com',
              prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Informe seu usuário';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpace.md),
          _fieldLabel('Senha'),
          const SizedBox(height: 6),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            style: Theme.of(context).textTheme.bodyLarge,
            cursorColor: tokens.brand,
            onFieldSubmitted: (_) => _handleLogin(),
            decoration: InputDecoration(
              hintText: 'Sua senha de acesso',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19),
              suffixIcon: IconButton(
                onPressed:
                    () => setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 19,
                ),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Informe sua senha';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpace.xxs),
          Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: Checkbox(
                  value: _remember,
                  onChanged:
                      (value) => setState(() => _remember = value ?? true),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: const VisualDensity(
                    horizontal: -4,
                    vertical: -4,
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: AppPressable(
                  onTap: () => setState(() => _remember = !_remember),
                  haptic: false,
                  scale: 0.99,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'Lembrar acesso',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: _openSupport,
                child: const Text('Esqueci a senha'),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          AppButton(
            label: 'Entrar',
            loading: _loading,
            trailingIcon: Icons.arrow_forward_rounded,
            onPressed: _loading ? null : () => _handleLogin(),
          ),
          if (_biometricSaved && _biometricAvailable) ...[
            const SizedBox(height: AppSpace.xs),
            AppButton(
              label: 'Entrar com biometria',
              icon: Icons.fingerprint_rounded,
              variant: AppButtonVariant.secondary,
              height: 50,
              onPressed: _loading ? null : _loginWithBiometrics,
            ),
          ],
        ],
      ),
    );
  }

  Widget _fieldLabel(String label) {
    final tokens = AppTokens.of(context);
    return Text(
      label,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: tokens.textSecondary,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _buildFooter() {
    final tokens = AppTokens.of(context);
    return Column(
      children: [
        Text(
          AppConfig.companyName,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: tokens.textSecondary,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Atendimento ${AppConfig.supportHours} · ${AppConfig.supportPhone}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: tokens.textTertiary,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _errorPanel(String message) {
    final tokens = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: tokens.criticalSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: tokens.critical.withValues(alpha: 0.26)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, color: tokens.critical, size: 18),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.text, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
