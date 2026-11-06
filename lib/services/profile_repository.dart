import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/app_constants.dart';
import '../models/profile.dart';
import '../models/profile_contact.dart';

/// All Firestore access for the profiles collection lives here.
/// Screens and providers never query Firestore directly — clean
/// separation of UI, business logic, and data (paper §4.6).
class ProfileRepository {
  ProfileRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection(AppConstants.colProfiles);

  /// Stream a single profile (used for the signed-in user).
  Stream<Profile?> watchProfile(String uid) {
    return _col.doc(uid).snapshots().map(
        (doc) => doc.exists ? Profile.fromDoc(doc) : null);
  }

  Future<Profile?> getProfile(String uid) async {
    final doc = await _col.doc(uid).get();
    return doc.exists ? Profile.fromDoc(doc) : null;
  }

  // ---- private contact record (paper Table 3.6) ---------------------------

  DocumentReference<Map<String, dynamic>> _contactRef(String uid) => _col
      .doc(uid)
      .collection(AppConstants.subPrivate)
      .doc(AppConstants.docContact);

  /// The owner's (or, for researcher-admins, anyone's) private record.
  Stream<ProfileContact?> watchContact(String uid) {
    return _contactRef(uid).snapshots().map((doc) =>
        doc.exists ? ProfileContact.fromMap(doc.data() ?? const {}) : null);
  }

  Future<ProfileContact?> getContact(String uid) async {
    final doc = await _contactRef(uid).get();
    return doc.exists ? ProfileContact.fromMap(doc.data() ?? const {}) : null;
  }

  /// Saves a researcher-prepared profile as HIDDEN (paper §3.5.4 and
  /// Table 3.14), in one batch: the public profile, the hidden-ID entry,
  /// the private contact record, and the claim key for the phone number.
  /// The profile never appears to other users, not even for a moment.
  Future<void> createPreparedProfile(
    Profile profile, {
    required ProfileContact contact,
    required String byUid,
  }) {
    final batch = _db.batch();
    final farm = contact.farmLocation;
    batch.set(_col.doc(profile.userId), {
      ...profile.toMap(),
      'approxLocation': farm == null ? null : ProfileContact.approximate(farm),
      'hidden': true,
      'hiddenAt': FieldValue.serverTimestamp(),
    });
    batch.set(_db.collection(AppConstants.colHiddenProfiles).doc(profile.userId), {
      'hiddenAt': FieldValue.serverTimestamp(),
      'hiddenBy': byUid,
    });
    batch.set(_contactRef(profile.userId), contact.toMap());
    final phone = contact.phone;
    if (phone != null && phone.isNotEmpty) {
      batch.set(
        _db.collection(AppConstants.colClaimKeys).doc(phone),
        {
          'profileIds': FieldValue.arrayUnion([profile.userId])
        },
        SetOptions(merge: true),
      );
    }
    return batch.commit();
  }

  // ---- Profile claiming (paper §3.5.4) ------------------------------------
  //
  // A farmer who joins the separately consented testing phase signs in
  // with phone verification. The app then finds the researcher-prepared
  // profile recorded under the same verified number and copies it to the
  // new account. The paper's design does this in a Cloud Function; here
  // the security rules check the same conditions instead:
  //  - the researchers recorded the verified number for that profile
  //    (claimKeys/{number}, readable only by that number's owner);
  //  - it has not been claimed and is not a researcher account;
  //  - the copy and its private record are identical to the originals
  //    except for the claim fields;
  //  - the copy and the "claimed" mark are written together.

  /// Unclaimed prepared profiles recorded under this verified
  /// [e164Phone]. Usually one, but family members may share a phone, so
  /// the farmer picks.
  Future<List<DocumentSnapshot<Map<String, dynamic>>>> findClaimableProfiles({
    required String e164Phone,
    required String uid,
  }) async {
    final key =
        await _db.collection(AppConstants.colClaimKeys).doc(e164Phone).get();
    final ids = List<String>.from(key.data()?['profileIds'] ?? const []);
    final found = <DocumentSnapshot<Map<String, dynamic>>>[];
    for (final id in ids.take(10)) {
      if (id == uid) continue;
      final doc = await _col.doc(id).get();
      final data = doc.data();
      if (data == null || data['claimedBy'] != null) continue;
      if (data['roles'] is Map && (data['roles'] as Map)['admin'] == true) {
        continue;
      }
      found.add(doc);
    }
    return found;
  }

  /// Copies the prepared profile and its private record to [uid] and
  /// marks the original claimed, in one batch. A hidden profile stays
  /// hidden: the farmer (or a researcher) shows it when the testing-phase
  /// consent allows.
  Future<void> claimProfile({
    required DocumentSnapshot<Map<String, dynamic>> prepared,
    required String uid,
  }) async {
    final data = prepared.data();
    if (data == null) throw StateError('That profile no longer exists.');
    final contact = await _contactRef(prepared.id).get();
    final batch = _db.batch();
    batch.set(_col.doc(uid), {
      ...data,
      'claimedFrom': prepared.id,
      'claimedAt': FieldValue.serverTimestamp(),
    });
    batch.update(prepared.reference, {
      'claimedBy': uid,
      'claimedAt': FieldValue.serverTimestamp(),
    });
    if (contact.exists) {
      batch.set(_contactRef(uid), contact.data()!);
    }
    if (data['hidden'] == true) {
      batch.set(_db.collection(AppConstants.colHiddenProfiles).doc(uid), {
        'hiddenAt': FieldValue.serverTimestamp(),
        'hiddenBy': uid,
      });
    }
    return batch.commit();
  }

  /// R13: shows (or stops showing) the owner's number to other users, for
  /// calls and SMS. Only the number in the owner's private record can be
  /// shared; the security rules check this too.
  Future<void> setPublicPhone({required String uid, required bool share}) async {
    String? phone;
    if (share) {
      phone = (await getContact(uid))?.phone;
      if (phone == null || phone.isEmpty) {
        throw StateError('No mobile number is recorded for this profile.');
      }
    }
    await _col.doc(uid).update({'publicPhone': phone});
  }

  /// One-time move for profiles saved before the private record existed:
  /// copies phone, email, the exact farm point and the device answers to
  /// profiles/{uid}/private/contact, records the claim key, keeps only
  /// the rounded farm area on the public profile, and deletes the rest.
  /// Researcher-admins only. Returns how many profiles were moved.
  Future<int> moveContactsToPrivate() async {
    final snap = await _col.get();
    var moved = 0;
    for (final doc in snap.docs) {
      final data = doc.data();
      if (!ProfileContact.fields.any(data.containsKey)) continue;
      final contact = ProfileContact.fromMap(data);
      final farm = contact.farmLocation;
      final isAdmin =
          data['roles'] is Map && (data['roles'] as Map)['admin'] == true;
      final batch = _db.batch();
      batch.set(_contactRef(doc.id), contact.toMap(), SetOptions(merge: true));
      batch.update(doc.reference, {
        for (final f in ProfileContact.fields) f: FieldValue.delete(),
        'photoUrls': FieldValue.delete(),
        'approxLocation': farm == null ? null : ProfileContact.approximate(farm),
      });
      final phone = contact.phone;
      if (phone != null &&
          phone.isNotEmpty &&
          !isAdmin &&
          data['claimedFrom'] == null &&
          data['claimedBy'] == null) {
        batch.set(
          _db.collection(AppConstants.colClaimKeys).doc(phone),
          {
            'profileIds': FieldValue.arrayUnion([doc.id])
          },
          SetOptions(merge: true),
        );
      }
      await batch.commit();
      moved++;
    }
    return moved;
  }

  /// Researcher-admin records which cooperative confirmed a farmer
  /// (only where the farmer agreed to cooperative confirmation, C5).
  Future<void> setCooperative(String uid, String? cooperativeId) {
    return _col.doc(uid).update({'cooperativeId': cooperativeId});
  }

  /// Researcher-admin changes a profile's verification level (Table 3.4).
  Future<void> setVerificationLevel(String uid, int level) {
    return _col.doc(uid).update({'verificationLevel': level});
  }

  /// Hides or unhides a profile in one batch: the flag on the profile
  /// and the entry in the public list of hidden IDs always agree.
  Future<void> setHidden({
    required String uid,
    required bool hidden,
    required String byUid,
  }) {
    final batch = _db.batch();
    final marker = _db.collection(AppConstants.colHiddenProfiles).doc(uid);
    batch.update(_col.doc(uid), {
      'hidden': hidden,
      'hiddenAt': hidden ? FieldValue.serverTimestamp() : null,
    });
    if (hidden) {
      batch.set(marker, {
        'hiddenAt': FieldValue.serverTimestamp(),
        'hiddenBy': byUid,
      });
    } else {
      batch.delete(marker);
    }
    return batch.commit();
  }

  /// IDs of every hidden profile, live.
  Stream<Set<String>> watchHiddenIds() {
    return _db
        .collection(AppConstants.colHiddenProfiles)
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet());
  }

  /// Admin list view — newest first. Ordered by createdAt so the
  /// researcher sees their most recent field entries on top.
  Stream<List<Profile>> watchAllProfiles({String? barangay}) {
    Query<Map<String, dynamic>> q =
        _col.orderBy('createdAt', descending: true);
    if (barangay != null && barangay.isNotEmpty) {
      q = q.where('barangay', isEqualTo: barangay);
    }
    return q.snapshots().map(
        (snap) => snap.docs.map(Profile.fromDoc).toList());
  }
}
