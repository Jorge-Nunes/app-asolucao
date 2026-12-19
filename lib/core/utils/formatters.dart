import 'package:intl/intl.dart';

final DateFormat _timeFormat = DateFormat('HH:mm');
final DateFormat _dayTimeFormat = DateFormat('dd/MM • HH:mm');
final DateFormat _dayFormat = DateFormat('dd/MM/yyyy');
final DateFormat _fullFormat = DateFormat('dd/MM/yyyy HH:mm');
final NumberFormat _distanceDecimal = NumberFormat('0.0', 'pt_BR');
final NumberFormat _distanceInteger = NumberFormat.decimalPattern('pt_BR');

String formatTime(DateTime value) => _timeFormat.format(value.toLocal());

String formatDayTime(DateTime value) => _dayTimeFormat.format(value.toLocal());

String formatDay(DateTime value) => _dayFormat.format(value.toLocal());

String formatFullDateTime(DateTime value) =>
    _fullFormat.format(value.toLocal());

String formatDuration(Duration duration) {
  if (duration.inSeconds < 60) {
    return '${duration.inSeconds}s';
  }
  final days = duration.inDays;
  final hours = duration.inHours.remainder(24);
  final minutes = duration.inMinutes.remainder(60);
  if (days > 0) {
    return '${days}d ${hours}h';
  }
  if (hours > 0) {
    return '${hours}h ${minutes.toString().padLeft(2, '0')}min';
  }
  return '${minutes}min';
}

String formatDistance(double kilometers) {
  if (kilometers < 1) {
    return '${(kilometers * 1000).round()} m';
  }
  if (kilometers < 100) {
    return '${_distanceDecimal.format(kilometers)} km';
  }
  return '${_distanceInteger.format(kilometers)} km';
}

String formatSpeed(double kmh) => '${kmh.round()} km/h';

String relativeTime(DateTime value) {
  final now = DateTime.now();
  final diff = now.difference(value.toLocal());
  if (diff.isNegative) return 'agora';
  if (diff.inSeconds < 45) return 'agora';
  if (diff.inMinutes < 1) return 'agora';
  if (diff.inMinutes < 60) return 'há ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'há ${diff.inHours} h';
  if (diff.inDays == 1) return 'ontem';
  if (diff.inDays < 30) return 'há ${diff.inDays} dias';
  return formatDay(value);
}

/// Idade de uma leitura usada no aviso de comunicação.
///
/// Diferente de [relativeTime], não usa "ontem": o card precisa de uma frase
/// que funcione depois de "Sem comunicação".
String offlineAge(DateTime value) {
  final now = DateTime.now();
  final diff = now.difference(value.toLocal());
  if (diff.isNegative || diff.inMinutes < 1) return 'agora';
  if (diff.inMinutes < 60) return 'há ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'há ${diff.inHours} h';
  if (diff.inDays == 1) return 'há 1 dia';
  if (diff.inDays < 30) return 'há ${diff.inDays} dias';
  return 'desde ${formatDay(value)}';
}

String twoDigits(int value) => value.toString().padLeft(2, '0');

String formatClock(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);
  if (hours > 0) {
    return '${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}';
  }
  return '${twoDigits(minutes)}:${twoDigits(seconds)}';
}
