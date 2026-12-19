import 'package:traccar_manager/core/utils/trip_analysis.dart';

/// Duração-base (em 1x) do replay de um trajeto.
///
/// O replay acompanha o tempo em movimento do veículo em vez de comprimir
/// qualquer rota em um valor fixo. Assim, um trajeto de 20 minutos continua
/// curto, enquanto um dia inteiro de operação não passa em poucos segundos.
Duration replayDurationFor(TripAnalysis analysis) {
  final movingSeconds = analysis.movingDuration.inSeconds;
  final seconds = movingSeconds > 0 ? movingSeconds / 20 : 90;
  return Duration(seconds: seconds.clamp(45, 360).round());
}
