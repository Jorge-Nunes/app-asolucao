class Event {
  final int id;
  final String type;
  final DateTime serverTime;
  final int deviceId;
  final int? positionId;
  final int? geofenceId;
  final Map<String, dynamic> attributes;

  Event({
    required this.id,
    required this.type,
    required this.serverTime,
    required this.deviceId,
    this.positionId,
    this.geofenceId,
    this.attributes = const {},
  });

  factory Event.fromJson(Map<String, dynamic> json) {
    return Event(
      id: json['id'] as int? ?? 0,
      type: json['type'] as String? ?? 'general',
      serverTime:
          DateTime.tryParse(
            json['serverTime'] as String? ?? json['eventTime'] as String? ?? '',
          ) ??
          DateTime.now(),
      deviceId: json['deviceId'] as int? ?? 0,
      positionId: json['positionId'] as int?,
      geofenceId: json['geofenceId'] as int?,
      attributes:
          json['attributes'] is Map<String, dynamic>
              ? json['attributes'] as Map<String, dynamic>
              : {},
    );
  }

  String get readableTitle {
    switch (type) {
      case 'deviceOnline':
        return 'Dispositivo Conectado';
      case 'deviceOffline':
        return 'Dispositivo Desconectado';
      case 'deviceMoving':
        return 'Veículo em Movimento';
      case 'deviceStopped':
        return 'Veículo Parado';
      case 'deviceOverspeed':
        return 'Excesso de Velocidade';
      case 'geofenceEnter':
        return 'Entrada em Cerca Virtual';
      case 'geofenceExit':
        return 'Saída de Cerca Virtual';
      case 'ignitionOn':
        return 'Ignição Ligada';
      case 'ignitionOff':
        return 'Ignição Desligada';
      case 'alarm':
        final alarm = attributes['alarm'] as String? ?? '';
        if (alarm == 'sos') return 'Alerta: Botão de Pânico (SOS)';
        if (alarm == 'powerCut') return 'Alerta: Bateria Desconectada';
        if (alarm == 'vibration') {
          return 'Alerta: Vibração / Movimento Indevido';
        }
        return 'Alerta de Segurança ($alarm)';
      default:
        return 'Evento ($type)';
    }
  }

  bool get isAlert =>
      type.startsWith('alarm') ||
      type == 'deviceOverspeed' ||
      type == 'geofenceExit';
}
