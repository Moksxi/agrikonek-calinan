import 'package:agrikonek_calinan/models/listing.dart';
import 'package:agrikonek_calinan/core/l10n/app_language.dart';
import 'package:agrikonek_calinan/features/listings/widgets/listing_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Listing', () {
    test('fromMap round-trips core fields', () {
      final listing = Listing.fromMap('lst1', {
        'ownerId': 'uid123',
        'ownerName': 'Mang Nelson Alvaro',
        'ownerBarangay': 'Wangan',
        'title': 'Durian (Puyat)',
        'category': 'Fruits',
        'description': 'Sweet, freshly harvested',
        'unit': 'kg',
        'price': 120,
        'modes': ['sale', 'barter'],
        'photoUrls': ['https://example.com/p.jpg'],
        'status': 'active',
      });

      expect(listing.listingId, 'lst1');
      expect(listing.ownerName, 'Mang Nelson Alvaro');
      expect(listing.ownerBarangay, 'Wangan');
      expect(listing.price, 120);
      expect(listing.modes,
          containsAll([ListingMode.sale, ListingMode.barter]));
      expect(listing.status, ListingStatus.active);

      final map = listing.toMap();
      expect(map['title'], 'Durian (Puyat)');
      expect(map['modes'], ['sale', 'barter']);
      expect(map['price'], 120);
    });

    test('handles missing/empty map defensively', () {
      final listing = Listing.fromMap('x', {});
      expect(listing.title, '');
      expect(listing.category, 'Others');
      expect(listing.price, isNull);
      expect(listing.modes, [ListingMode.sale]);
      expect(listing.status, ListingStatus.active);
      expect(listing.photoUrls, isEmpty);
    });

    test('barter-only listing carries null price', () {
      final listing = Listing.fromMap('b', {
        'title': 'Chicken manure for compost',
        'modes': ['barter'],
      });
      expect(listing.price, isNull);
      expect(listing.modes, [ListingMode.barter]);
    });
  });

  group('Listing prices and bids (R5, R6)', () {
    test('older listings accept bids and have one price', () {
      final listing = Listing.fromMap('old', {'price': 50, 'modes': ['sale']});
      expect(listing.acceptsBids, isTrue);
      expect(listing.priceVaries, isFalse);
      expect(listing.isPriceRange, isFalse);
      expect(listing.biddable, isTrue);
    });

    test('a range, "price varies" and the bid setting round-trip', () {
      final range = Listing.fromMap('r', {
        'price': 40,
        'priceMax': 60,
        'acceptsBids': false,
        'modes': ['sale'],
      });
      expect(range.isPriceRange, isTrue);
      expect(range.biddable, isFalse);
      final map = range.toMap();
      expect(map['priceMax'], 60);
      expect(map['acceptsBids'], isFalse);
      expect(map['priceVaries'], isFalse);

      final varies = Listing.fromMap('v', {'priceVaries': true, 'modes': ['sale']});
      expect(varies.price, isNull);
      expect(varies.forSale, isTrue);
      expect(varies.biddable, isTrue);
    });

    test('a barter-only listing cannot be bid on', () {
      final listing = Listing.fromMap('b', {'modes': ['barter']});
      expect(listing.forSale, isFalse);
      expect(listing.biddable, isFalse);
    });

    test('price labels', () {
      Listing l(Map<String, dynamic> m) => Listing.fromMap('x', m);
      expect(listingPriceLabel(l({'price': 1250, 'unit': 'sack'})), '₱1,250 / sack');
      expect(listingPriceLabel(l({'price': 40, 'priceMax': 60, 'unit': 'kg'})),
          '₱40–60 / kg');
      expect(listingPriceLabel(l({'priceVaries': true, 'unit': 'pot'})),
          'Price varies / pot');
      expect(
          listingPriceLabel(l({'priceVaries': true}), AppLanguage.cebuano),
          'Mag-agad ang presyo');
      expect(listingPriceLabel(l({'modes': ['barter']})), 'Barter');
    });
  });
}
