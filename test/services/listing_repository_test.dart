// The pure feed logic of ListingRepository: keyword search, which
// listings stay in the feed, and hiding listings of hidden profiles.
import 'package:agrikonek_calinan/models/listing.dart';
import 'package:agrikonek_calinan/services/listing_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Listing _listing({
  String id = 'l1',
  String ownerId = 'o1',
  String status = 'active',
  DateTime? availableTo,
}) =>
    Listing(
      listingId: id,
      ownerId: ownerId,
      ownerName: 'Ana',
      ownerBarangay: 'Wangan',
      title: 'Durian',
      category: 'Fruits',
      status: status == 'active' ? ListingStatus.active : ListingStatus.closed,
      availableTo: availableTo,
    );

void main() {
  group('ListingRepository.filterByKeyword', () {
    final listings = [
      Listing.fromMap('1', {
        'title': 'Durian (Puyat)',
        'description': 'Sweet variety',
        'category': 'Fruits',
        'ownerName': 'Nelson Alvaro',
        'ownerBarangay': 'Wangan',
      }),
      Listing.fromMap('2', {
        'title': 'Native eggs',
        'description': 'Free range',
        'category': 'Poultry & Eggs',
        'ownerName': 'Maria Santos',
        'ownerBarangay': 'Lamanan',
      }),
    ];

    test('empty query returns everything', () {
      expect(ListingRepository.filterByKeyword(listings, ''), hasLength(2));
      expect(ListingRepository.filterByKeyword(listings, '   '), hasLength(2));
    });

    test('matches title case-insensitively', () {
      final result = ListingRepository.filterByKeyword(listings, 'DURIAN');
      expect(result, hasLength(1));
      expect(result.first.listingId, '1');
    });

    test('matches owner name and barangay', () {
      expect(ListingRepository.filterByKeyword(listings, 'santos'),
          hasLength(1));
      expect(ListingRepository.filterByKeyword(listings, 'wangan'),
          hasLength(1));
    });

    test('matches category and description', () {
      expect(ListingRepository.filterByKeyword(listings, 'poultry'),
          hasLength(1));
      expect(ListingRepository.filterByKeyword(listings, 'free range'),
          hasLength(1));
    });

    test('no match returns empty list', () {
      expect(
          ListingRepository.filterByKeyword(listings, 'carabao'), isEmpty);
    });
  });

  group('ListingRepository.isOpenForFeed', () {
    final now = DateTime(2026, 10, 23, 15);

    test('active listings with no end date stay in the feed', () {
      expect(ListingRepository.isOpenForFeed(_listing(), now), isTrue);
    });

    test('closed listings leave the feed', () {
      expect(
          ListingRepository.isOpenForFeed(_listing(status: 'closed'), now),
          isFalse);
    });

    test('the "available until" day counts until midnight', () {
      final today = _listing(availableTo: DateTime(2026, 10, 23));
      final yesterday = _listing(availableTo: DateTime(2026, 10, 22));
      expect(ListingRepository.isOpenForFeed(today, now), isTrue);
      expect(ListingRepository.isOpenForFeed(yesterday, now), isFalse);
    });
  });

  group('ListingRepository.withoutHiddenOwners', () {
    final listings = [
      _listing(id: 'l1', ownerId: 'visible'),
      _listing(id: 'l2', ownerId: 'hiddenUser'),
      _listing(id: 'l3', ownerId: 'visible'),
    ];

    test('drops only listings from hidden owners', () {
      final result =
          ListingRepository.withoutHiddenOwners(listings, {'hiddenUser'});
      expect(result.map((l) => l.listingId), ['l1', 'l3']);
    });

    test('keeps everything when nobody is hidden', () {
      expect(ListingRepository.withoutHiddenOwners(listings, {}), listings);
    });
  });
}
