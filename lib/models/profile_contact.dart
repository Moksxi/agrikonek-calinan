import 'package:cloud_firestore/cloud_firestore.dart';

/// The private part of a profile (paper Table 3.6), kept in
/// profiles/{uid}/private/contact. Only the owner, researcher-admins, and
/// (for claiming) the person whose verified phone number it holds can
/// read it; other users never receive these fields.
class ProfileContact {
  const ProfileContact({
    this.phone,
    this.email,
    this.farmLocation,
    this.farmSizeNote,
    this.deviceType,
    this.dataPlan,
  });

  /// Mobile number in +639XXXXXXXXX form.
  final String? phone;

  /// The managed sign-in address created at profiling.
  final String? email;

  /// Exact farm point, saved only with consent item C3.
  final GeoPoint? farmLocation;
  final String? farmSizeNote;
  final String? deviceType;
  final String? dataPlan;

  /// The fields that moved here from the public profile.
  static const fields = [
    'phone',
    'email',
    'farmLocation',
    'farmSizeNote',
    'deviceType',
    'dataPlan',
  ];

  Map<String, dynamic> toMap() => {
        'phone': phone,
        'email': email,
        'farmLocation': farmLocation,
        'farmSizeNote': farmSizeNote,
        'deviceType': deviceType,
        'dataPlan': dataPlan,
      };

  factory ProfileContact.fromMap(Map<String, dynamic> map) => ProfileContact(
        phone: map['phone'] as String?,
        email: map['email'] as String?,
        farmLocation: map['farmLocation'] as GeoPoint?,
        farmSizeNote: map['farmSizeNote'] as String?,
        deviceType: map['deviceType'] as String?,
        dataPlan: map['dataPlan'] as String?,
      );

  /// The farm point rounded to two decimal places (about 1 km), which is
  /// all the public profile keeps: enough for the approximate-area map and
  /// the straight-line distance, never the exact farm.
  static GeoPoint approximate(GeoPoint p) => GeoPoint(
        (p.latitude * 100).roundToDouble() / 100,
        (p.longitude * 100).roundToDouble() / 100,
      );
}
