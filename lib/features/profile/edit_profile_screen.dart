import 'package:flutter/material.dart';
import 'package:traccar_manager/core/models/user_profile.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/services/session_user_store.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/theme/avatar_catalog.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';
import 'package:traccar_manager/core/widgets/user_avatar.dart';
import 'package:url_launcher/url_launcher.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  String? _avatarId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.name);
    _phoneController = TextEditingController(text: widget.profile.phone);
    _avatarId =
        AvatarCatalog.contains(widget.profile.avatarId)
            ? widget.profile.avatarId
            : null;
    _nameController.addListener(_onNameChanged);
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _onNameChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await SessionUserStore.instance.update(
        name: _nameController.text,
        phone: _phoneController.text,
        avatarId: _avatarId ?? '',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Perfil atualizado.')));
      Navigator.of(context).pop();
    } on TraccarApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Não foi possível salvar seu perfil. Tente novamente.';
      });
    }
  }

  Future<void> _openLicense() async {
    try {
      await launchUrl(
        Uri.parse('https://www.dicebear.com/licenses/'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // Sem ação: a atribuição continua visível em texto.
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.background,
      body: SafeArea(
        child: Column(
          children: [
            const AppHeader(
              title: 'Editar perfil',
              meta: 'Nome, telefone e caricatura',
              leading: AppBackButton(),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.screen,
                    AppSpace.xs,
                    AppSpace.screen,
                    AppSpace.xl,
                  ),
                  children: [
                    Center(
                      child: UserAvatar(
                        name: _nameController.text,
                        avatarId: _avatarId,
                        size: 104,
                        semanticLabel: 'Prévia do seu avatar',
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                    Text(
                      'Escolha sua caricatura',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'A escolha fica salva na sua conta e acompanha você em outros aparelhos.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppType.sans,
                        fontSize: 12,
                        height: 1.4,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    _buildAvatarGrid(tokens),
                    const SizedBox(height: AppSpace.sm),
                    _InitialsOption(
                      name: _nameController.text,
                      selected: _avatarId == null,
                      onTap: () {
                        AppHaptics.select();
                        setState(() => _avatarId = null);
                      },
                    ),
                    const SizedBox(height: AppSpace.xl),
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      maxLength: 80,
                      decoration: const InputDecoration(
                        labelText: 'Nome',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                        counterText: '',
                      ),
                      validator: (value) {
                        final name = value?.trim() ?? '';
                        if (name.isEmpty) return 'Informe seu nome.';
                        if (name.length < 2) {
                          return 'Use pelo menos 2 caracteres.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpace.sm),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      maxLength: 30,
                      decoration: const InputDecoration(
                        labelText: 'Telefone',
                        hintText: 'Opcional',
                        prefixIcon: Icon(Icons.phone_outlined),
                        counterText: '',
                      ),
                      onFieldSubmitted: (_) => _save(),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    TextFormField(
                      initialValue: widget.profile.email,
                      readOnly: true,
                      canRequestFocus: false,
                      enableInteractiveSelection: false,
                      style: TextStyle(
                        fontFamily: AppType.sans,
                        color: tokens.textSecondary,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'E-mail (login)',
                        helperText: 'Para trocar o e-mail, fale com o suporte.',
                        prefixIcon: Icon(Icons.alternate_email_rounded),
                        suffixIcon: Icon(Icons.lock_outline_rounded, size: 18),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: AppSpace.md),
                      _ErrorBanner(message: _error!),
                    ],
                    const SizedBox(height: AppSpace.lg),
                    AppPressable(
                      onTap: _openLicense,
                      haptic: false,
                      child: Text(
                        'Caricaturas: Avataaars, por Pablo Stanley, via DiceBear · CC BY 4.0',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppType.sans,
                          fontSize: 9.5,
                          height: 1.4,
                          color: tokens.textTertiary,
                          decoration: TextDecoration.underline,
                          decorationColor: tokens.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                AppSpace.xs,
                AppSpace.screen,
                AppSpace.sm,
              ),
              child: AppButton(
                label: 'Salvar alterações',
                icon: Icons.check_rounded,
                loading: _saving,
                onPressed: _saving ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarGrid(AppTokens tokens) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;
        const columns = 4;
        final tile = (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final option in AvatarCatalog.options)
              SizedBox(
                width: tile,
                child: _AvatarTile(
                  option: option,
                  selected: _avatarId == option.id,
                  name: _nameController.text,
                  onTap: () {
                    AppHaptics.select();
                    setState(() => _avatarId = option.id);
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AvatarTile extends StatelessWidget {
  const _AvatarTile({
    required this.option,
    required this.selected,
    required this.name,
    required this.onTap,
  });

  final AvatarOption option;
  final bool selected;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Semantics(
      selected: selected,
      label: option.label,
      child: AppPressable(
        onTap: onTap,
        haptic: false,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Column(
          children: [
            AnimatedContainer(
              duration: AppMotion.maybe(context, AppMotion.fast),
              curve: AppMotion.easeOut,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? tokens.brandSoft : Colors.transparent,
                border: Border.all(
                  color: selected ? tokens.brand : Colors.transparent,
                  width: 2,
                ),
              ),
              child: ExcludeSemantics(
                child: UserAvatar(name: name, avatarId: option.id, size: 58),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              option.label.replaceFirst('Caricatura ', ''),
              style: TextStyle(
                fontFamily: AppType.mono,
                fontSize: 9.5,
                height: 1.2,
                color: selected ? tokens.brand : tokens.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InitialsOption extends StatelessWidget {
  const _InitialsOption({
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return AppPressable(
      onTap: onTap,
      haptic: false,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: AnimatedContainer(
        duration: AppMotion.maybe(context, AppMotion.fast),
        curve: AppMotion.easeOut,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: selected ? tokens.brandSoft : tokens.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: selected ? tokens.brand : tokens.hairline),
        ),
        child: Row(
          children: [
            ExcludeSemantics(child: UserAvatar(name: name, size: 34)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Usar as iniciais do meu nome',
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: selected ? tokens.text : tokens.textSecondary,
                ),
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, size: 18, color: tokens.brand),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return AppSurface(
      color: tokens.criticalSoft,
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: tokens.critical),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: AppType.sans,
                fontSize: 12,
                height: 1.35,
                color: tokens.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
