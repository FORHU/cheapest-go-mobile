import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/features/hotels/components/stay_filters_sheet.dart';

import '../../test_helpers.dart';

/// The filter sheet against V2's panel: a Reset in the header once anything is chosen, and
/// the price range typed as well as dragged.
void main() {
  StayFilters? applied;

  Future<void> open(WidgetTester tester, {StayFilters filters = const StayFilters()}) async {
    applied = null;
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            applied = await showModalBottomSheet<StayFilters>(
              context: context,
              isScrollControlled: true,
              builder: (_) => StayFiltersSheet(
                filters: filters,
                priceFloor: 50,
                priceCeiling: 500,
                currency: 'USD',
                matching: (_) => 3,
              ),
            );
          },
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder minField() => find.widgetWithText(TextField, 'Min');
  Finder maxField() => find.widgetWithText(TextField, 'Max');

  testWidgets('Reset appears once something is chosen and clears it', (tester) async {
    await open(tester);
    expect(find.text('Reset'), findsNothing);

    await tester.tap(find.text('5 stars').first);
    await tester.pump();
    expect(find.text('Reset'), findsOneWidget);

    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(find.text('Reset'), findsNothing);
  });

  testWidgets('a typed minimum applies once typing pauses', (tester) async {
    await open(tester);
    expect(tester.widget<TextField>(minField()).controller!.text, '50');

    await tester.enterText(minField(), '120');
    await tester.pump(StayPriceFields.settle);
    await tester.pump();

    final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
    expect(slider.values.start, 120);
    expect(find.text('Reset'), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(applied?.minPrice, 120);
  });

  testWidgets('a minimum above the maximum is refused with a reason', (tester) async {
    await open(tester);

    await tester.enterText(minField(), '900');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(find.text("Minimum can't be more than the maximum."), findsOneWidget);
    expect(tester.widget<RangeSlider>(find.byType(RangeSlider)).values.start, 50);
  });

  testWidgets('an emptied field asks for a price', (tester) async {
    await open(tester);

    await tester.enterText(maxField(), '');
    await tester.pump(StayPriceFields.settle);
    await tester.pump();

    expect(find.text('Enter a price.'), findsOneWidget);
  });
}
