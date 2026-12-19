class Position {
  final int id;
  final int deviceId;
  final String? protocol;
  final DateTime serverTime;
  final DateTime deviceTime;
  final DateTime fixTime;
  final bool outdated;
  final bool valid;
  final double latitude;
  final double longitude;
  final double altitude;
  final double speed; // em nós (Traccar padrão) ou km/h
  final double course; // direção/rumo em graus (0-360)
  final String? address;
  final double? accuracy;
  final Map<String, dynamic> attributes;

  Position({
    required this.id,
    required this.deviceId,
    this.protocol,
    required this.serverTime,
    required this.deviceTime,
    required this.fixTime,
    this.outdated = false,
    this.valid = true,
    required this.latitude,
    required this.longitude,
    this.altitude = 0.0,
    required this.speed,
    required this.course,
    this.address,
    this.accuracy,
    this.attributes = const {},
  });

  factory Position.fromJson(Map<String, dynamic> json) {
    return Position(
      id: json['id'] as int? ?? 0,
      deviceId: json['deviceId'] as int? ?? 0,
      protocol: json['protocol'] as String?,
      serverTime:
          DateTime.tryParse(json['serverTime'] as String? ?? '') ??
          DateTime.now(),
      deviceTime:
          DateTime.tryParse(json['deviceTime'] as String? ?? '') ??
          DateTime.now(),
      fixTime:
          DateTime.tryParse(json['fixTime'] as String? ?? '') ?? DateTime.now(),
      outdated: json['outdated'] as bool? ?? false,
      valid: json['valid'] as bool? ?? true,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      altitude: (json['altitude'] as num?)?.toDouble() ?? 0.0,
      speed: (json['speed'] as num?)?.toDouble() ?? 0.0,
      course: (json['course'] as num?)?.toDouble() ?? 0.0,
      address: json['address'] as String?,
      accuracy: (json['accuracy'] as num?)?.toDouble(),
      attributes:
          json['attributes'] is Map<String, dynamic>
              ? json['attributes'] as Map<String, dynamic>
              : {},
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'deviceId': deviceId,
      'protocol': protocol,
      'serverTime': serverTime.toIso8601String(),
      'deviceTime': deviceTime.toIso8601String(),
      'fixTime': fixTime.toIso8601String(),
      'outdated': outdated,
      'valid': valid,
      'latitude': latitude,
      'longitude': longitude,
      'altitude': altitude,
      'speed': speed,
      'course': course,
      'address': address,
      'accuracy': accuracy,
      'attributes': attributes,
    };
  }

  // Velocidade convertida para Km/h (Traccar armazena em Knots por padrão: 1 nó = 1.852 km/h)
  double get speedKmh => speed * 1.852;

  // Status de Ignição
  bool get ignition => attributes['ignition'] == true;

  // Tensão da Bateria (V) — apenas valores plausíveis de tensão.
  double? get batteryVoltage {
    final v = attributes['battery'] ?? attributes['power'];
    if (v is num && v > 0 && v <= 30) return v.toDouble();
    return null;
  }

  // Percentual de bateria (0-100), comum em rastreadores GT06.
  int? get batteryLevelPercent {
    final v = attributes['batteryLevel'] ?? attributes['batteryPercent'];
    if (v is num && v >= 0 && v <= 100) return v.round();
    return null;
  }

  String get batteryDisplay {
    final percent = batteryLevelPercent;
    if (percent != null) return '$percent%';
    final voltage = batteryVoltage;
    if (voltage != null) return '${voltage.toStringAsFixed(1)} V';
    return '—';
  }

  // Odômetro acumulado em Km — null quando o rastreador não envia o dado
  double? get totalDistanceKm {
    final d = attributes['totalDistance'] ?? attributes['distance'];
    if (d is num) return d.toDouble() / 1000.0;
    return null;
  }

  // Quantidade de Satélites — null quando indisponível
  int? get satellites {
    final s = attributes['sat'];
    if (s is num) return s.toInt();
    return null;
  }

  // Movimento
  bool get isMoving => (attributes['motion'] == true) || (speedKmh > 3.0);

  // Estado de bloqueio reportado pelo rastreador na última posição.
  bool? get blocked {
    final value = attributes['blocked'] ?? attributes['out1'];
    return value is bool ? value : null;
  }

  bool get isBlocked => blocked == true;
}
