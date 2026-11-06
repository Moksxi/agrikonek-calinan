import 'package:agrikonek_calinan/features/listings/widgets/listing_map_preview.dart';
import 'package:agrikonek_calinan/models/profile_contact.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProfileContact (Table 3.6)', () {
    test('round-trips every private field', () {
      final contact = ProfileContact.fromMap(const {
        'phone': '+639171234567',
        'email': 'ana@agrikonek.test',
        'farmLocation': GeoPoint(7.192345, 125.454321),
        'farmSizeNote': 'about 1 ha',
        'deviceType': 'Android',
        'dataPlan': 'Weekly promo',
      });
      final map = contact.toMap();
      expect(map.keys.toSet(), ProfileContact.fields.toSet());
      expect(map['phone'], '+639171234567');
      expect(map['email'], 'ana@agrikonek.test');
      expect(map['deviceType'], 'Android');
    });

    test('handles an empty record defensively', () {
      final contact = ProfileContact.fromMap(const {});
      expect(contact.phone, isNull);
      expect(contact.farmLocation, isNull);
    });
  });

  group('Approximate farm area', () {
    test('the public profile keeps the farm point rounded to about 1 km', () {
      final p = ProfileContact.approximate(const GeoPoint(7.192345, 125.454321));
      expect(p.latitude, closeTo(7.19, 1e-9));
      expect(p.longitude, closeTo(125.45, 1e-9));
    });

    test('the map rounds again, so an exact point never shows', () {
      final point = ListingMapPreview.approximate(
          const GeoPoint(7.192345, 125.454321));
      expect(point.latitude, closeTo(7.19, 1e-9));
      expect(point.longitude, closeTo(125.45, 1e-9));
    });
  });
}
