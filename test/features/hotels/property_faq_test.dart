import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/features/hotels/components/property_faq.dart';

import '../../test_helpers.dart';

/// The property FAQ, against V2's `propertyFaqs` and its tests.
void main() {
  test('asks only what this property can answer, in V2 order', () {
    final faqs = propertyFaqs(
      checkInTime: '15:00',
      checkOutTime: '11:00',
      facilities: ['Free private parking', 'Outdoor swimming pool', 'Free WiFi', 'Garden'],
      importantInfo: '  Bring a passport.  ',
    );

    expect(faqs.map((f) => f.key), [
      FaqKey.checkIn,
      FaqKey.checkOut,
      FaqKey.parking,
      FaqKey.wifi,
      FaqKey.pool,
      FaqKey.important,
    ]);
    expect(faqs[0].value, '3:00 PM');
    expect(faqs[1].value, '11:00 AM');
    // The facility as the hotel words it, which carries free/paid and on-site.
    expect(faqs[2].value, 'free private parking');
    expect(faqs.last.verbatim, 'Bring a passport.');
  });

  test('a property with nothing to say gets the three general questions', () {
    expect(propertyFaqs(facilities: const []).map((f) => f.key), [
      FaqKey.fallbackCancellation,
      FaqKey.fallbackPayment,
      FaqKey.fallbackModification,
    ]);
  });

  test('stay times read as V2 prints them', () {
    expect(formatStayTime('00:30'), '12:30 AM');
    expect(formatStayTime('12:00'), '12:00 PM');
    expect(formatStayTime('after 2pm'), 'after 2pm');
    expect(formatStayTime('  '), isNull);
  });

  testWidgets('each question opens to its answer, naming the hotel', (tester) async {
    await pumpScreen(
      tester,
      const SingleChildScrollView(
        child: PropertyFaq(propertyName: 'Bayside Grand', facilities: ['Free WiFi']),
      ),
    );

    expect(find.text('Frequently asked questions'), findsOneWidget);
    expect(find.text('Is WiFi available at Bayside Grand?'), findsOneWidget);
    expect(find.text('Yes, WiFi is available at the property.'), findsNothing);

    await tester.tap(find.text('Is WiFi available at Bayside Grand?'));
    await tester.pumpAndSettle();
    expect(find.text('Yes, WiFi is available at the property.'), findsOneWidget);
  });

  testWidgets('a property with no name has no FAQ', (tester) async {
    await pumpScreen(tester, const PropertyFaq(propertyName: ' ', facilities: ['Free WiFi']));
    expect(find.text('Frequently asked questions'), findsNothing);
  });
}
