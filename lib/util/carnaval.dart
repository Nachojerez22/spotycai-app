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

/// Viernes de Carnaval (la Final del Concurso en el Falla): dos días antes
/// del domingo de Carnaval. Es el día al que cuenta atrás la app.
DateTime carnavalFriday(int year) => carnavalSunday(year).subtract(const Duration(days: 2));

/// Estado del Carnaval respecto a [now].
class CarnavalStatus {
  CarnavalStatus._(this.friday, this.daysLeft, this.isNow);

  /// Cuenta atrás hasta el viernes de Carnaval. Del viernes al domingo de
  /// Piñata (nueve días) se considera que ya es Carnaval.
  factory CarnavalStatus.at(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    for (final year in [today.year, today.year + 1]) {
      final friday = carnavalFriday(year);
      final end = carnavalSunday(year).add(const Duration(days: 7));
      if (!today.isAfter(end)) {
        final isNow = !today.isBefore(friday);
        return CarnavalStatus._(friday, isNow ? 0 : friday.difference(today).inDays, isNow);
      }
    }
    final friday = carnavalFriday(today.year + 1);
    return CarnavalStatus._(friday, friday.difference(today).inDays, false);
  }

  final DateTime friday;
  final int daysLeft;
  final bool isNow;
}
