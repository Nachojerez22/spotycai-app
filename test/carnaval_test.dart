import 'package:flutter_test/flutter_test.dart';
import 'package:spotycai/util/carnaval.dart';

void main() {
  test('Pascua de años conocidos', () {
    expect(easterSunday(2024), DateTime(2024, 3, 31));
    expect(easterSunday(2025), DateTime(2025, 4, 20));
    expect(easterSunday(2026), DateTime(2026, 4, 5));
    expect(easterSunday(2027), DateTime(2027, 3, 28));
  });

  test('domingo de Carnaval = 7 semanas antes de Pascua', () {
    expect(carnavalSunday(2025), DateTime(2025, 3, 2));
    expect(carnavalSunday(2026), DateTime(2026, 2, 15));
    expect(carnavalSunday(2027), DateTime(2027, 2, 7));
  });

  test('cuenta atrás y semana de Carnaval', () {
    final dic = CarnavalStatus.at(DateTime(2026, 11, 30));
    expect(dic.sunday, DateTime(2027, 2, 7));
    expect(dic.daysLeft, 69);
    expect(dic.isNow, isFalse);

    expect(CarnavalStatus.at(DateTime(2027, 2, 4)).isNow, isTrue); // jueves
    expect(CarnavalStatus.at(DateTime(2027, 2, 14)).isNow, isTrue); // Piñata
    final after = CarnavalStatus.at(DateTime(2027, 2, 15));
    expect(after.isNow, isFalse);
    expect(after.sunday.year, 2028);
  });
}
