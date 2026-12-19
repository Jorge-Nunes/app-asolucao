class Device {
  final int id;
  final String name;
  final String uniqueId; // Placa ou IMEI
  final String status; // online, offline, unknown
  final DateTime? lastUpdate;
  final int? positionId;
  final String? category; // car, truck, motorcycle, bus, etc.
  final String? phone;
  final String? model;
  final String? contact;
  final bool disabled;
  final Map<String, dynamic> attributes;

  Device({
    required this.id,
    required this.name,
    required this.uniqueId,
    required this.status,
    this.lastUpdate,
    this.positionId,
    this.category,
    this.phone,
    this.model,
    this.contact,
    this.disabled = false,
    this.attributes = const {},
  });

  factory Device.fromJson(Map<String, dynamic> json) {
    return Device(
      id: json['id'] as int,
      name: json['name'] as String? ?? 'Veículo ${json['id']}',
      uniqueId: json['uniqueId'] as String? ?? '',
      status: json['status'] as String? ?? 'offline',
      lastUpdate:
          json['lastUpdate'] != null
              ? DateTime.tryParse(json['lastUpdate'] as String)
              : null,
      positionId: json['positionId'] as int?,
      category: json['category'] as String? ?? 'car',
      phone: json['phone'] as String?,
      model: json['model'] as String?,
      contact: json['contact'] as String?,
      disabled: json['disabled'] as bool? ?? false,
      attributes:
          json['attributes'] is Map<String, dynamic>
              ? json['attributes'] as Map<String, dynamic>
              : {},
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'uniqueId': uniqueId,
      'status': status,
      'lastUpdate': lastUpdate?.toIso8601String(),
      'positionId': positionId,
      'category': category,
      'phone': phone,
      'model': model,
      'contact': contact,
      'disabled': disabled,
      'attributes': attributes,
    };
  }

  bool get isBlocked =>
      attributes['blocked'] == true || attributes['out1'] == true;

  Device copyWith({
    String? name,
    String? status,
    String? phone,
    String? model,
    String? contact,
    bool? disabled,
    Map<String, dynamic>? attributes,
  }) {
    return Device(
      id: id,
      name: name ?? this.name,
      uniqueId: uniqueId,
      status: status ?? this.status,
      lastUpdate: lastUpdate,
      positionId: positionId,
      category: category,
      phone: phone ?? this.phone,
      model: model ?? this.model,
      contact: contact ?? this.contact,
      disabled: disabled ?? this.disabled,
      attributes: attributes ?? this.attributes,
    );
  }

  /// Placa do veículo, quando disponível nos atributos do Traccar.
  ///
  /// O `uniqueId` é o identificador do rastreador (IMEI/serial) e nunca deve
  /// ser exibido como placa. Quando o servidor não envia `placa`/`plate`,
  /// tentamos usar o nome do dispositivo se ele tiver formato de placa.
  String? get plate {
    const keys = [
      'placa',
      'plate',
      'licensePlate',
      'license_plate',
      'vehiclePlate',
      'vehicle_plate',
      'fleet.plate',
    ];
    for (final key in keys) {
      final value = attributes[key];
      if (value is String && value.trim().isNotEmpty) {
        final normalized = _normalizePlate(value);
        if (normalized.isNotEmpty) return normalized;
      }
    }

    final normalizedName = _normalizePlate(name);
    if (RegExp(r'^[A-Z]{3}[0-9][A-Z0-9][0-9]{2}$').hasMatch(normalizedName)) {
      return normalizedName;
    }
    return null;
  }

  String get plateOrFallback => plate ?? 'SEM PLACA';

  static String _normalizePlate(String value) {
    return value.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  }
}
