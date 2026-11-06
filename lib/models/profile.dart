import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/app_constants.dart';
import '../core/l10n/app_language.dart';

/// Root entity of the system (Figure 5 of the Capstone paper).
/// Created by the researcher-admin during field profiling.
class Profile {
  const Profile({
    required this.userId,
    required this.fullName,
    required this.roles,
    required this.barangay,
    this.products = const [],
    this.barterWillingness = false,
    this.preferredTradeResources = const [],
    this.approxLocation,
    this.publicPhone,
    this.consentGiven = false,
    this.hidden = false,
    this.verificationLevel = 0,
    this.cooperativeId,
    this.claimedBy,
    this.claimedFrom,
    this.createdAt,
    this.updatedAt,
  });

  final String userId;
  final String fullName;
  final List<String> roles; // seller | buyer | trader | admin
  final String barangay;

  /// What the farm produces (durian, eggs, manure, ...).
  final List<String> products;
  final bool barterWillingness;
  final List<String> preferredTradeResources;

  /// The farm point rounded to about 1 km (ProfileContact.approximate),
  /// saved only with consent item C3. The exact point, the phone number,
  /// the sign-in email and the device answers live in the private
  /// contact record (paper Table 3.6), never here.
  final GeoPoint? approxLocation;

  /// The number other users may call or text (R13), shown only when the
  /// owner turns it on in My profile. Written only through
  /// ProfileRepository.setPublicPhone, never by toMap.
  final String? publicPhone;

  final bool consentGiven;

  /// Hidden by the farmer or an admin: the profile and its listings leave
  /// the marketplace, and others see "This profile is unavailable."
  /// Written only through ProfileRepository.setHidden, never by toMap,
  /// so saving other profile edits can never unhide it by accident.
  final bool hidden;

  /// Table 3.4 of the paper: 1 = the researchers met the person in
  /// Calinan; 2 = level 1 plus the cooperative confirmed membership, with
  /// the person's consent (C5). 0 = not recorded (older accounts).
  /// Set only by researcher-admins; the security rules stop owners from
  /// changing it.
  final int verificationLevel;

  /// The cooperative or association that confirmed membership. Saved only
  /// when the farmer agreed to cooperative confirmation (consent item C5).
  /// Set by researcher-admins; owners cannot change it.
  final String? cooperativeId;

  /// Claim status (paper §3.5.4). On a researcher-prepared profile,
  /// [claimedBy] is the phone-verified account that took it over; on that
  /// account's own profile, [claimedFrom] is the prepared profile it was
  /// copied from. Both are written only by the claim, never by toMap.
  final String? claimedBy;
  final String? claimedFrom;

  /// A prepared profile that has moved to a phone sign-in.
  bool get isClaimed => claimedBy != null;

  static const levelVisited = 1;
  static const levelCooperativeConfirmed = 2;

  /// What other users see, per Table 3.4, in the chosen language.
  String? verificationLabelFor(AppLanguage language) =>
      switch (verificationLevel) {
        levelVisited =>
          tr(language, 'Visited by researchers', 'Gibisita sa mga researcher'),
        levelCooperativeConfirmed => tr(
            language, 'Cooperative-confirmed', 'Gikumpirma sa kooperatiba'),
        _ => null,
      };
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isAdmin => roles.contains('admin');

  Profile copyWith({
    String? fullName,
    List<String>? roles,
    String? barangay,
    List<String>? products,
    bool? barterWillingness,
    List<String>? preferredTradeResources,
    GeoPoint? approxLocation,
    bool? consentGiven,
    String? cooperativeId,
  }) {
    return Profile(
      userId: userId,
      fullName: fullName ?? this.fullName,
      roles: roles ?? this.roles,
      barangay: barangay ?? this.barangay,
      products: products ?? this.products,
      barterWillingness: barterWillingness ?? this.barterWillingness,
      preferredTradeResources:
          preferredTradeResources ?? this.preferredTradeResources,
      approxLocation: approxLocation ?? this.approxLocation,
      publicPhone: publicPhone,
      consentGiven: consentGiven ?? this.consentGiven,
      hidden: hidden,
      verificationLevel: verificationLevel,
      cooperativeId: cooperativeId ?? this.cooperativeId,
      claimedBy: claimedBy,
      claimedFrom: claimedFrom,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fullName': fullName,
      'roles': {
        for (final role in AppConstants.allRoles) role: roles.contains(role),
      },
      'barangay': barangay,
      'products': products,
      'barterWillingness': barterWillingness,
      'preferredTradeResources': preferredTradeResources,
      'approxLocation': approxLocation,
      'consentGiven': consentGiven,
      'verificationLevel': verificationLevel,
      'cooperativeId': cooperativeId,
      'createdAt': createdAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt!),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory Profile.fromMap(String id, Map<String, dynamic> map) {
    return Profile(
      userId: id,
      fullName: (map['fullName'] ?? '') as String,
      roles: _rolesFromMap(map['roles']),
      barangay: (map['barangay'] ?? '') as String,
      products: List<String>.from(map['products'] ?? const []),
      barterWillingness: (map['barterWillingness'] ?? false) as bool,
      preferredTradeResources:
          List<String>.from(map['preferredTradeResources'] ?? const []),
      approxLocation: map['approxLocation'] as GeoPoint?,
      publicPhone: map['publicPhone'] as String?,
      consentGiven: (map['consentGiven'] ?? false) as bool,
      hidden: (map['hidden'] ?? false) == true,
      verificationLevel: _levelFromMap(map['verificationLevel']),
      cooperativeId: map['cooperativeId'] as String?,
      claimedBy: map['claimedBy'] as String?,
      claimedFrom: map['claimedFrom'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  factory Profile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Profile.fromMap(doc.id, doc.data() ?? const {});

  static int _levelFromMap(Object? raw) {
    if (raw is num) {
      final level = raw.toInt();
      if (level == levelVisited || level == levelCooperativeConfirmed) {
        return level;
      }
    }
    return 0;
  }

  /// `roles` is stored as a `{role: bool}` map (e.g. `{admin: true,
  /// seller: false}`); only roles set to `true` are active. Older
  /// documents may still store `roles` as a `List<String>` of active
  /// role names — both shapes are accepted defensively.
  static List<String> _rolesFromMap(dynamic raw) {
    if (raw is Map) {
      return raw.entries
          .where((e) => e.value == true)
          .map((e) => e.key.toString())
          .toList();
    }
    if (raw is Iterable) {
      return List<String>.from(raw);
    }
    return const [];
  }
}
