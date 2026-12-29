import 'package:flutter_test/flutter_test.dart';

import 'package:zawaj_chat_app/screens/profile_setup_screen.dart';

void main() {
  test('calculateAge handles a birthday that has already occurred this year', () {
    final now = DateTime.now();
    final birthDate = DateTime(now.year - 25, now.month, now.day);
    expect(calculateAge(birthDate), 25);
  });

  test('calculateAge subtracts one before the birthday', () {
    final now = DateTime.now();
    final birthdayLaterThisYear = DateTime(now.year - 25, now.month, now.day + 1);
    expect(calculateAge(birthdayLaterThisYear), 24);
  });
}
