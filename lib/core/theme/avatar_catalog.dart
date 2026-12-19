/// Catálogo fixo de caricaturas embutidas no app.
///
/// As imagens são locais (assets/avatars) e o usuário guarda apenas o id em
/// `attributes.avatar`. Ids fora do catálogo caem no avatar de iniciais.
class AvatarOption {
  const AvatarOption({
    required this.id,
    required this.label,
    required this.asset,
  });

  final String id;
  final String label;
  final String asset;
}

class AvatarCatalog {
  AvatarCatalog._();

  static const options = <AvatarOption>[
    AvatarOption(
      id: 'avatar_01',
      label: 'Caricatura 01',
      asset: 'assets/avatars/avatar_01.webp',
    ),
    AvatarOption(
      id: 'avatar_02',
      label: 'Caricatura 02',
      asset: 'assets/avatars/avatar_02.webp',
    ),
    AvatarOption(
      id: 'avatar_03',
      label: 'Caricatura 03',
      asset: 'assets/avatars/avatar_03.webp',
    ),
    AvatarOption(
      id: 'avatar_04',
      label: 'Caricatura 04',
      asset: 'assets/avatars/avatar_04.webp',
    ),
    AvatarOption(
      id: 'avatar_05',
      label: 'Caricatura 05',
      asset: 'assets/avatars/avatar_05.webp',
    ),
    AvatarOption(
      id: 'avatar_06',
      label: 'Caricatura 06',
      asset: 'assets/avatars/avatar_06.webp',
    ),
    AvatarOption(
      id: 'avatar_07',
      label: 'Caricatura 07',
      asset: 'assets/avatars/avatar_07.webp',
    ),
    AvatarOption(
      id: 'avatar_08',
      label: 'Caricatura 08',
      asset: 'assets/avatars/avatar_08.webp',
    ),
    AvatarOption(
      id: 'avatar_09',
      label: 'Caricatura 09',
      asset: 'assets/avatars/avatar_09.webp',
    ),
    AvatarOption(
      id: 'avatar_10',
      label: 'Caricatura 10',
      asset: 'assets/avatars/avatar_10.webp',
    ),
    AvatarOption(
      id: 'avatar_11',
      label: 'Caricatura 11',
      asset: 'assets/avatars/avatar_11.webp',
    ),
    AvatarOption(
      id: 'avatar_12',
      label: 'Caricatura 12',
      asset: 'assets/avatars/avatar_12.webp',
    ),
  ];

  static final Map<String, AvatarOption> _byId = {
    for (final option in options) option.id: option,
  };

  static AvatarOption? find(String? id) {
    if (id == null) return null;
    return _byId[id.trim()];
  }

  static String? assetFor(String? id) => find(id)?.asset;

  static bool contains(String? id) => find(id) != null;
}
