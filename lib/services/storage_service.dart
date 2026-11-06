import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';

/// Cloud Storage uploads for listing photos (Blaze plan).
///
/// Best-effort by design: if an upload fails (no signal, or the rules
/// refuse the file), the method returns the photos that made it instead
/// of throwing, so a farmer never loses a filled-in listing form. The
/// form tells the farmer when some photos did not upload.
///
/// Only listing photos are stored. No farm or consent photographs are
/// taken or uploaded (paper Table 3.14).
class StorageService {
  StorageService([FirebaseStorage? storage]) : _storage = storage;

  // Lazily resolved so constructing the service never throws.
  final FirebaseStorage? _storage;

  FirebaseStorage get _instance => _storage ?? FirebaseStorage.instance;

  /// Uploads listing photos under listings/{ownerUid}/. Returns the
  /// download URLs of the photos that made it.
  Future<List<String>> uploadListingPhotos({
    required String ownerUid,
    required List<File> files,
  }) async {
    final folder = '${AppConstants.storageListingsFolder}/$ownerUid';
    final urls = <String>[];
    final stamp = DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < files.length; i++) {
      try {
        final ref = _instance.ref('$folder/${stamp}_$i.jpg');
        await ref.putFile(
          files[i],
          SettableMetadata(contentType: 'image/jpeg'),
        );
        urls.add(await ref.getDownloadURL());
      } catch (e) {
        // One failure usually means no signal: skip the remaining files
        // instead of stalling the form on each one.
        debugPrint('StorageService: upload failed, posting without the '
            'remaining photos: $e');
        break;
      }
    }
    return urls;
  }
}
