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

  test('viernes de Carnaval = dos días antes del domingo', () {
    expect(carnavalFriday(2026), DateTime(2026, 2, 13));
    expect(carnavalFriday(2027), DateTime(2027, 2, 5));
  });

  test('cuenta atrás hasta el viernes y semana de Carnaval', () {
    final dic = CarnavalStatus.at(DateTime(2026, 11, 30));
    expect(dic.friday, DateTime(2027, 2, 5));
    expect(dic.daysLeft, 67);
    expect(dic.isNow, isFalse);

    expect(CarnavalStatus.at(DateTime(2027, 2, 4)).daysLeft, 1); // jueves: mañana
    expect(CarnavalStatus.at(DateTime(2027, 2, 5)).isNow, isTrue); // viernes
    expect(CarnavalStatus.at(DateTime(2027, 2, 14)).isNow, isTrue); // Piñata
    final after = CarnavalStatus.at(DateTime(2027, 2, 15));
    expect(after.isNow, isFalse);
    expect(after.friday.year, 2028);
  });
}
