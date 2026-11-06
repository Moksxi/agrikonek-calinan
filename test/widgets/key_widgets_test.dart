// Widget tests for the key widgets named in paper §3.11 (layer 2):
// listing cards, the bid dialog, the barter composer and message bubbles.
// Each is built on its own, with no Firebase connection.
import 'package:agrikonek_calinan/core/l10n/app_language.dart';
import 'package:agrikonek_calinan/features/chat/screens/chat_screen.dart';
import 'package:agrikonek_calinan/features/listings/widgets/listing_card.dart';
import 'package:agrikonek_calinan/features/offers/screens/place_bid_sheet.dart';
import 'package:agrikonek_calinan/features/offers/screens/propose_barter_sheet.dart';
import 'package:agrikonek_calinan/models/listing.dart';
import 'package:agrikonek_calinan/models/message.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

final _durian = sampleListing();

final _compost = sampleListing(
  id: 'l2',
  title: 'Compost',
  category: 'Compost & By-products',
  price: null,
  unit: null,
  modes: [ListingMode.barter],
);

void main() {
  group('Listing card', () {
    testWidgets('shows title, price, seller, category and barter tag',
        (tester) async {
      var tapped = false;
      await pumpApp(
          tester, ListingCard(listing: _durian, onTap: () => tapped = true));

      expect(find.text('Durian'), findsOneWidget);
      expect(find.text('₱120 / kg'), findsOneWidget);
      expect(find.text('Ana Cruz · Wangan'), findsOneWidget);
      expect(find.text('Fruits'), findsOneWidget);
      expect(find.text('Open to barter'), findsOneWidget);

      await tester.tap(find.byType(ListingCard));
      expect(tapped, isTrue);
    });

    testWidgets('a barter-only listing in Cebuano says Baylo',
        (tester) async {
      await pumpApp(tester, ListingCard(listing: _compost, onTap: () {}),
          language: AppLanguage.cebuano);

      expect(find.text('Baylo'), findsOneWidget);
      expect(find.text('Abono ug uban pa'), findsOneWidget);
      expect(find.text('Pwede i-baylo'), findsOneWidget);
    });
  });

  group('Listing card prices (R5, R6)', () {
    testWidgets('a price range shows both ends', (tester) async {
      await pumpApp(tester,
          ListingCard(listing: sampleListing(price: 40, priceMax: 60), onTap: () {}));
      expect(find.text('₱40–60 / kg'), findsOneWidget);
    });

    testWidgets('"price varies" in both languages', (tester) async {
      final listing = sampleListing(price: null, priceVaries: true);
      await pumpApp(tester, ListingCard(listing: listing, onTap: () {}));
      expect(find.text('Price varies / kg'), findsOneWidget);

      await pumpApp(tester, ListingCard(listing: listing, onTap: () {}),
          language: AppLanguage.cebuano);
      expect(find.text('Mag-agad ang presyo / kg'), findsOneWidget);
    });

    testWidgets('a listing with bids turned off says Fixed price',
        (tester) async {
      await pumpApp(tester,
          ListingCard(listing: sampleListing(acceptsBids: false), onTap: () {}));
      expect(find.text('Fixed price'), findsOneWidget);

      await pumpApp(tester, ListingCard(listing: sampleListing(), onTap: () {}));
      expect(find.text('Fixed price'), findsNothing);
    });
  });

  group('Bid dialog', () {
    testWidgets('shows the asking price and refuses an invalid amount',
        (tester) async {
      await pumpApp(tester, PlaceBidSheet(listing: _durian));
      await tester.pumpAndSettle();

      expect(find.text('Place a Bid'), findsOneWidget);
      expect(find.text('Asking price: ₱120 / kg'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'abc');
      await tester.ensureVisible(find.text('SEND BID'));
      await tester.tap(find.text('SEND BID'));
      await tester.pump();

      expect(find.text('Enter a valid amount'), findsOneWidget);
    });
  });

  group('Barter composer', () {
    testWidgets('starts with the listing as the item wanted', (tester) async {
      await pumpApp(tester, ProposeBarterSheet(listing: _durian),
          user: FakeUser());

      expect(find.text('Propose a Barter'), findsOneWidget);
      expect(find.text('You give'), findsOneWidget);
      expect(find.text('You receive'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Durian'), findsOneWidget);
    });

    testWidgets('asks for something to offer before sending', (tester) async {
      await pumpApp(tester, ProposeBarterSheet(listing: _durian),
          user: FakeUser());

      await tester.ensureVisible(find.text('SEND PROPOSAL'));
      await tester.tap(find.text('SEND PROPOSAL'));
      await tester.pump();

      expect(find.text('Add at least one item you are offering.'),
          findsOneWidget);
      // No confirmation dialog: nothing is sent.
      expect(find.text('Send this proposal?'), findsNothing);
    });
  });

  group('Message bubble', () {
    testWidgets('my message sits on the right; theirs on the left',
        (tester) async {
      await pumpApp(
        tester,
        Column(children: [
          MessageBubble(
            mine: true,
            message: Message(
              messageId: 'm1',
              conversationId: 'c1',
              senderId: 'buyer1',
              text: 'Pwede pa ba?',
              sentAt: DateTime(2026, 11, 1, 9, 30),
            ),
          ),
          const MessageBubble(
            mine: false,
            message: Message(
              messageId: 'm2',
              conversationId: 'c1',
              senderId: 'seller1',
              text: 'Oo, naa pa.',
            ),
          ),
        ]),
      );

      final aligns = tester
          .widgetList<Align>(find.descendant(
              of: find.byType(MessageBubble), matching: find.byType(Align)))
          .toList();
      expect(aligns.first.alignment, Alignment.centerRight);
      expect(aligns.last.alignment, Alignment.centerLeft);
      expect(find.text('Pwede pa ba?'), findsOneWidget);
      // A message not yet confirmed by the server says so.
      expect(find.text('Sending...'), findsOneWidget);
    });
  });
}
