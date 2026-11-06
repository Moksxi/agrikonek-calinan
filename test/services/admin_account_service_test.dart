import 'dart:math';

import 'package:agrikonek_calinan/services/admin_account_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AdminAccountService.generateStarterPassword', () {
    test('uses only unambiguous characters and the requested length', () {
      final password = AdminAccountService.generateStarterPassword();
      expect(password.length, 8);
      for (final c in password.split('')) {
        expect(AdminAccountService.passwordAlphabet.contains(c), isTrue);
      }
    });

    test('is not repeated across calls', () {
      final passwords = {
        for (var i = 0; i < 50; i++)
          AdminAccountService.generateStarterPassword()
      };
      expect(passwords.length, 50);
    });

    test('accepts an injected random source', () {
      final a = AdminAccountService.generateStarterPassword(random: Random(1));
      final b = AdminAccountService.generateStarterPassword(random: Random(1));
      expect(a, b);
    });
  });
}
