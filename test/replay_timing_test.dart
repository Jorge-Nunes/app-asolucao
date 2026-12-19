import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/utils/replay_timing.dart';
import 'package:traccar_manager/core/utils/trip_analysis.dart';

TripAnalysis _analysis({
  required Duration duration,
  required Duration stopped,
}) {
  return TripAnalysis(
    distanceKm: 10,
    duration: duration,
    stoppedDuration: stopped,
    maxSpeedKmh: 60,
    avgSpeedKmh: 30,
    stops: const [],
  );
}

void main() {
  group('replayDurationFor', () {
    test('usa o tempo em movimento, não a duração total', () {
      final result = replayDurationFor(
        _analysis(
          duration: const Duration(hours: 8),
          stopped: const Duration(hours: 7),
        ),
      );

      expect(result, const Duration(minutes: 3));
    });

    test('mantém um piso para trajetos curtos', () {
      final result = replayDurationFor(
        _analysis(duration: const Duration(minutes: 5), stopped: Duration.zero),
      );

      expect(result, const Duration(seconds: 45));
    });

    test('aplica um teto para operações muito longas', () {
      final result = replayDurationFor(
        _analysis(duration: const Duration(hours: 20), stopped: Duration.zero),
      );

      expect(result, const Duration(minutes: 6));
    });

    test('usa um padrão quando não há tempo em movimento', () {
      final result = replayDurationFor(
        _analysis(
          duration: const Duration(hours: 3),
          stopped: const Duration(hours: 3),
        ),
      );

      expect(result, const Duration(seconds: 90));
    });
  });
}
