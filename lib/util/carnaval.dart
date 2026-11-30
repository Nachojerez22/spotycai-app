/// Fechas del Carnaval de Cádiz, calculadas a partir de la Pascua.
library;

/// Domingo de Pascua (algoritmo gregoriano anónimo, "Meeus/Jones/Butcher").
DateTime easterSunday(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = ((h + l - 7 * m + 114) % 31) + 1;
  return DateTime(year, month, day);
}

/// Domingo de Carnaval: siete semanas antes de Pascua.
DateTime carnavalSunday(int year) => easterSunday(year).subtract(const Duration(days: 49));

/// Estado del Carnaval respecto a [now].
class CarnavalStatus {
  CarnavalStatus._(this.sunday, this.daysLeft, this.isNow);

  /// Días de fiesta en la calle: del jueves anterior al domingo de Piñata.
  factory CarnavalStatus.at(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    for (final year in [today.year, today.year + 1]) {
      final sunday = carnavalSunday(year);
      final start = sunday.subtract(const Duration(days: 3));
      final end = sunday.add(const Duration(days: 7));
      if (!today.isAfter(end)) {
        final isNow = !today.isBefore(start);
        return CarnavalStatus._(sunday, isNow ? 0 : sunday.difference(today).inDays, isNow);
      }
    }
    final sunday = carnavalSunday(today.year + 1);
    return CarnavalStatus._(sunday, sunday.difference(today).inDays, false);
  }

  final DateTime sunday;
  final int daysLeft;
  final bool isNow;
}
