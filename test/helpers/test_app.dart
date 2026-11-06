// Shared setup for the widget tests: sample data and a pump helper that
// wraps a widget the way app.dart wraps every screen (theme, chosen
// language, Riverpod), with no Firebase connection.
import 'package:agrikonek_calinan/core/l10n/app_language.dart';
import 'package:agrikonek_calinan/core/theme/app_theme.dart';
import 'package:agrikonek_calinan/features/auth/providers/auth_providers.dart';
import 'package:agrikonek_calinan/models/listing.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands in for a signed-in Firebase user; only the uid is used.
class FakeUser implements User {
  FakeUser([this._uid = 'buyer1']);

  final String _uid;

  @override
  String get uid => _uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A listing with sensible defaults; override only what a test is about.
Listing sampleListing({
  String id = 'l1',
  String title = 'Durian',
  String category = 'Fruits',
  num? price = 120,
  num? priceMax,
  bool priceVaries = false,
  bool acceptsBids = true,
  String? unit = 'kg',
  List<ListingMode> modes = const [ListingMode.sale, ListingMode.barter],
}) =>
    Listing(
      listingId: id,
      ownerId: 'seller1',
      ownerName: 'Ana Cruz',
      ownerBarangay: 'Wangan',
      title: title,
      category: category,
      price: price,
      priceMax: priceMax,
      priceVaries: priceVaries,
      acceptsBids: acceptsBids,
      unit: unit,
      modes: modes,
    );

/// Builds [child] on a 360 x 800 phone screen, in [language], with [user]
/// as the signed-in user (or nobody).
Future<void> pumpApp(
  WidgetTester tester,
  Widget child, {
  User? user,
  AppLanguage language = AppLanguage.english,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    sharedPreferencesProvider.overrideWithValue(prefs),
    authStateProvider.overrideWith((ref) => Stream<User?>.value(user)),
  ]);
  addTearDown(container.dispose);
  // Resolve the signed-in user before the widget reads it.
  container.listen(authStateProvider, (_, __) {});
  await container.read(authStateProvider.future);

  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: AppTheme.light,
      builder: (context, page) =>
          LanguageScope(language: language, child: page!),
      home: Scaffold(body: child),
    ),
  ));
  await tester.pump();
}
