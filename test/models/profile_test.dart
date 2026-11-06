import 'package:agrikonek_calinan/core/l10n/app_language.dart';
import 'package:agrikonek_calinan/models/profile.dart';
import 'package:agrikonek_calinan/models/profile_contact.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Profile', () {
    test('fromMap round-trips core fields', () {
      final profile = Profile.fromMap('uid123', {
        'fullName': 'Mang Nelson Alvaro',
        'roles': ['seller', 'trader'],
        'barangay': 'Wangan',
        'products': ['durian', 'banana'],
        'barterWillingness': true,
        'consentGiven': true,
      });

      expect(profile.userId, 'uid123');
      expect(profile.fullName, 'Mang Nelson Alvaro');
      expect(profile.roles, containsAll(['seller', 'trader']));
      expect(profile.isAdmin, isFalse);
      expect(profile.barterWillingness, isTrue);

      final map = profile.toMap();
      expect(map['fullName'], 'Mang Nelson Alvaro');
      expect(map['barangay'], 'Wangan');
      expect(map['products'], ['durian', 'banana']);
    });

    test('handles missing/empty map defensively', () {
      final profile = Profile.fromMap('x', {});
      expect(profile.fullName, '');
      expect(profile.roles, isEmpty);
      expect(profile.consentGiven, isFalse);
    });

    test('isAdmin reflects roles', () {
      final admin = Profile.fromMap('a', {'roles': ['admin']});
      expect(admin.isAdmin, isTrue);
    });

    test('fromMap reads roles stored as a {role: bool} map', () {
      final profile = Profile.fromMap('uid123', {
        'fullName': 'Mang Nelson Alvaro',
        'roles': {
          'admin': true,
          'seller': false,
          'buyer': true,
          'trader': false,
        },
      });

      expect(profile.roles, containsAll(['admin', 'buyer']));
      expect(profile.roles, isNot(contains('seller')));
      expect(profile.roles, isNot(contains('trader')));
      expect(profile.isAdmin, isTrue);
    });

    test('toMap writes roles as a {role: bool} map', () {
      const profile = Profile(
        userId: 'uid123',
        fullName: 'Mang Nelson Alvaro',
        roles: ['seller', 'trader'],
        barangay: 'Wangan',
      );

      final map = profile.toMap();
      expect(map['roles'], {
        'seller': true,
        'buyer': false,
        'trader': true,
        'admin': false,
      });
    });
  });

  group('Public and private fields (Table 3.6)', () {
    test('toMap never writes a private field', () {
      final map = Profile.fromMap('a', {
        'fullName': 'Ana',
        'barangay': 'Wangan',
        'phone': '+639171234567',
        'email': 'ana@agrikonek.test',
        'farmLocation': const GeoPoint(7.19, 125.45),
      }).toMap();
      for (final field in ProfileContact.fields) {
        expect(map.containsKey(field), isFalse, reason: field);
      }
    });

    test('keeps the approximate farm area for the map', () {
      final p = Profile.fromMap('a', {
        'approxLocation': const GeoPoint(7.19, 125.45),
      });
      expect(p.approxLocation?.latitude, 7.19);
      expect(p.toMap()['approxLocation'], const GeoPoint(7.19, 125.45));
    });

    test('the shared number is read but never written by toMap (R13)', () {
      final p = Profile.fromMap('a', {'publicPhone': '+639171234567'});
      expect(p.publicPhone, '+639171234567');
      expect(p.toMap().containsKey('publicPhone'), isFalse);
      expect(Profile.fromMap('b', {}).publicPhone, isNull);
    });
  });

  group('Verification level (Table 3.4)', () {
    test('reads levels 1 and 2 and their labels', () {
      final visited = Profile.fromMap('a', {'verificationLevel': 1});
      final coop = Profile.fromMap('b', {'verificationLevel': 2});
      expect(visited.verificationLevel, Profile.levelVisited);
      expect(visited.verificationLabelFor(AppLanguage.english),
          startsWith('Visited by researchers'));
      expect(visited.verificationLabelFor(AppLanguage.cebuano),
          startsWith('Gibisita sa mga researcher'));
      expect(coop.verificationLevel, Profile.levelCooperativeConfirmed);
      expect(coop.verificationLabelFor(AppLanguage.english),
          startsWith('Cooperative-confirmed'));
    });

    test('anything else means not recorded, with no label', () {
      expect(Profile.fromMap('c', {}).verificationLevel, 0);
      expect(Profile.fromMap('d', {'verificationLevel': 7}).verificationLevel, 0);
      expect(Profile.fromMap('e', {}).verificationLabelFor(AppLanguage.english),
          isNull);
    });

    test('profile edits keep the level', () {
      final p = Profile.fromMap('a', {
        'fullName': 'Ana',
        'roles': ['seller'],
        'barangay': 'Wangan',
        'verificationLevel': 2,
      });
      expect(p.toMap()['verificationLevel'], 2);
      expect(p.copyWith(fullName: 'Ana B.').verificationLevel, 2);
    });
  });

  group('Hiding (study consent terms)', () {
    test('reads the hidden flag and defaults to visible', () {
      expect(Profile.fromMap('a', {'hidden': true}).hidden, isTrue);
      expect(Profile.fromMap('b', {}).hidden, isFalse);
      expect(Profile.fromMap('c', {'hidden': 'yes'}).hidden, isFalse);
    });

    test('toMap never writes hidden, so profile edits cannot unhide', () {
      final profile = Profile.fromMap('a', {
        'fullName': 'Ana',
        'roles': ['seller'],
        'barangay': 'Wangan',
        'hidden': true,
      });
      expect(profile.toMap().containsKey('hidden'), isFalse);
      expect(profile.copyWith(fullName: 'Ana B.').hidden, isTrue);
    });
  });

  group('Claiming (paper 3.5.4)', () {
    test('reads claimedBy and claimedFrom', () {
      final prepared = Profile.fromMap('prep1', {'claimedBy': 'phoneUser'});
      final claimed = Profile.fromMap('phoneUser', {'claimedFrom': 'prep1'});
      expect(prepared.isClaimed, isTrue);
      expect(claimed.isClaimed, isFalse);
      expect(claimed.claimedFrom, 'prep1');
    });

    test('toMap never writes the claim fields', () {
      final p = Profile.fromMap('a', {
        'fullName': 'Ana',
        'barangay': 'Wangan',
        'claimedBy': 'x',
        'claimedFrom': 'y',
      });
      final map = p.toMap();
      expect(map.containsKey('claimedBy'), isFalse);
      expect(map.containsKey('claimedFrom'), isFalse);
      expect(map.containsKey('claimedAt'), isFalse);
    });

    test('profile keeps its cooperative through edits (C5)', () {
      final p = Profile.fromMap('a', {'cooperativeId': 'coop1'});
      expect(p.cooperativeId, 'coop1');
      expect(p.copyWith(fullName: 'Ana').cooperativeId, 'coop1');
      expect(p.toMap()['cooperativeId'], 'coop1');
    });
  });
}
