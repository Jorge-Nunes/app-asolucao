import 'package:traccar_manager/core/models/event.dart';
import 'package:traccar_manager/core/models/position.dart';

/// Escolhe a posição que melhor representa o momento de um alerta.
///
/// O Traccar normalmente envia `positionId` no evento. Quando ele não está
/// disponível (ou não aparece na janela consultada), usamos a posição mais
/// próxima do horário do evento.
Position? closestPositionToEvent(Event event, List<Position> positions) {
  if (positions.isEmpty) return null;

  final positionId = event.positionId;
  if (positionId != null) {
    for (final position in positions) {
      if (position.id == positionId) return position;
    }
  }

  Position best = positions.first;
  var bestDelta = _delta(best.fixTime, event.serverTime);
  for (final position in positions.skip(1)) {
    final delta = _delta(position.fixTime, event.serverTime);
    if (delta < bestDelta) {
      best = position;
      bestDelta = delta;
    }
  }
  return best;
}

Duration _delta(DateTime a, DateTime b) => a.difference(b).abs();
