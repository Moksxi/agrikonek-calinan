import 'package:cloud_firestore/cloud_firestore.dart';

enum ListingStatus { active, closed }

enum ListingMode { sale, barter, auction }

/// A product or farm resource posted for sale, barter, or auction.
/// ownerName / ownerBarangay are STRATEGICALLY DENORMALIZED from Profile
/// so the marketplace feed renders without an extra read per card
/// (free-tier read budget protection).
class Listing {
  const Listing({
    required this.listingId,
    required this.ownerId,
    required this.ownerName,
    required this.ownerBarangay,
    required this.title,
    required this.category,
    this.description = '',
    this.unit,
    this.price,
    this.priceMax,
    this.priceVaries = false,
    this.acceptsBids = true,
    this.modes = const [ListingMode.sale],
    this.photoUrls = const [],
    this.availableFrom,
    this.availableTo,
    this.status = ListingStatus.active,
    this.createdAt,
  });

  final String listingId;
  final String ownerId;
  final String ownerName; // denormalized
  final String ownerBarangay; // denormalized
  final String title;
  final String category;
  final String description;
  final String? unit; // kg, tray, sack...
  /// PHP per unit: the single price, or the low end of a range. Null
  /// for a barter-only listing or when the price varies.
  final num? price;

  /// The high end of a price range ("₱40–60 / kg"), or null (R5).
  final num? priceMax;

  /// "Price varies, ask the farmer" instead of a figure (R5).
  final bool priceVaries;

  /// Whether buyers may place bids (R6). A seller who sells only at the
  /// stated price turns this off; the security rules then refuse bids.
  final bool acceptsBids;
  final List<ListingMode> modes;
  final List<String> photoUrls;
  final DateTime? availableFrom;
  final DateTime? availableTo;
  final ListingStatus status;
  final DateTime? createdAt;

  /// For sale for cash (with a price, a range, or "price varies").
  bool get forSale => modes.contains(ListingMode.sale);

  bool get forBarter => modes.contains(ListingMode.barter);

  /// Buyers see "Place a Bid" only on listings for sale that accept bids.
  bool get biddable => forSale && acceptsBids;

  bool get isPriceRange =>
      price != null && priceMax != null && priceMax! > price!;

  Map<String, dynamic> toMap() {
    return {
      'ownerId': ownerId,
      'ownerName': ownerName,
      'ownerBarangay': ownerBarangay,
      'title': title,
      'category': category,
      'description': description,
      'unit': unit,
      'price': price,
      'priceMax': priceMax,
      'priceVaries': priceVaries,
      'acceptsBids': acceptsBids,
      'modes': modes.map((m) => m.name).toList(),
      'photoUrls': photoUrls,
      'availableFrom':
          availableFrom == null ? null : Timestamp.fromDate(availableFrom!),
      'availableTo':
          availableTo == null ? null : Timestamp.fromDate(availableTo!),
      'status': status.name,
      'createdAt': createdAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt!),
    };
  }

  factory Listing.fromMap(String id, Map<String, dynamic> map) {
    return Listing(
      listingId: id,
      ownerId: (map['ownerId'] ?? '') as String,
      ownerName: (map['ownerName'] ?? '') as String,
      ownerBarangay: (map['ownerBarangay'] ?? '') as String,
      title: (map['title'] ?? '') as String,
      category: (map['category'] ?? 'Others') as String,
      description: (map['description'] ?? '') as String,
      unit: map['unit'] as String?,
      price: map['price'] as num?,
      priceMax: map['priceMax'] as num?,
      priceVaries: map['priceVaries'] == true,
      acceptsBids: map['acceptsBids'] != false, // older listings: yes
      modes: (map['modes'] as List?)
              ?.map((m) => ListingMode.values.firstWhere(
                    (v) => v.name == m,
                    orElse: () => ListingMode.sale,
                  ))
              .toList() ??
          const [ListingMode.sale],
      photoUrls: List<String>.from(map['photoUrls'] ?? const []),
      availableFrom: (map['availableFrom'] as Timestamp?)?.toDate(),
      availableTo: (map['availableTo'] as Timestamp?)?.toDate(),
      status: ListingStatus.values.firstWhere(
        (v) => v.name == (map['status'] ?? 'active'),
        orElse: () => ListingStatus.active,
      ),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  factory Listing.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Listing.fromMap(doc.id, doc.data() ?? const {});
}
