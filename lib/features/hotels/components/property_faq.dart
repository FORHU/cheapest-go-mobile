import 'package:flutter/material.dart';

import 'package:cheapest_go_mobile/features/hotels/components/stay_chrome.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';

/// Which question, and what goes into its wording. V2's `FaqEntry`.
enum FaqKey { checkIn, checkOut, parking, wifi, pool, restaurant, important, fallbackCancellation, fallbackPayment, fallbackModification }

typedef FaqEntry = ({FaqKey key, String? value, String? verbatim});

final _parking = RegExp(r'parking|car park|garage|valet', caseSensitive: false);
final _wifi = RegExp(r'wi-?fi|internet', caseSensitive: false);
final _pool = RegExp(r'pool|swimming', caseSensitive: false);
final _restaurant = RegExp(r'restaurant|dining', caseSensitive: false);

/// V2's `formatStayTime`: "15:00" → "3:00 PM". Anything it cannot read is left as written.
String? formatStayTime(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(value);
    if (match == null) return value;
    final hours = int.parse(match[1]!);
    if (hours > 23) return value;
    final suffix = hours < 12 ? 'AM' : 'PM';
    return '${hours % 12 == 0 ? 12 : hours % 12}:${match[2]} $suffix';
}

/// The questions this property can actually answer, in V2's order: its hours, what it has,
/// then what it asks a guest to know. A property the supplier said nothing about gets V2's
/// three general questions instead. V2's `propertyFaqs`.
List<FaqEntry> propertyFaqs({
    String? checkInTime,
    String? checkOutTime,
    required List<String> facilities,
    String? importantInfo,
}) {
    final faqs = <FaqEntry>[];
    if (formatStayTime(checkInTime) case final time?) faqs.add((key: FaqKey.checkIn, value: time, verbatim: null));
    if (formatStayTime(checkOutTime) case final time?) faqs.add((key: FaqKey.checkOut, value: time, verbatim: null));

    String? find(RegExp pattern) => facilities.where(pattern.hasMatch).firstOrNull;
    if (find(_parking) case final parking?) {
        faqs.add((key: FaqKey.parking, value: parking.toLowerCase(), verbatim: null));
    }
    if (find(_wifi) != null) faqs.add((key: FaqKey.wifi, value: null, verbatim: null));
    if (find(_pool) case final pool?) faqs.add((key: FaqKey.pool, value: pool.toLowerCase(), verbatim: null));
    if (find(_restaurant) != null) faqs.add((key: FaqKey.restaurant, value: null, verbatim: null));

    final important = importantInfo?.trim();
    if (important != null && important.isNotEmpty) {
        faqs.add((key: FaqKey.important, value: null, verbatim: important));
    }

    if (faqs.isEmpty) {
        faqs.addAll([
            (key: FaqKey.fallbackCancellation, value: null, verbatim: null),
            (key: FaqKey.fallbackPayment, value: null, verbatim: null),
            (key: FaqKey.fallbackModification, value: null, verbatim: null),
        ]);
    }
    return faqs;
}

/// "Frequently asked questions", after the rooms, as V2's property page has it: a heading and
/// a column of questions between hairlines, each opening in place.
class PropertyFaq extends StatelessWidget {
    const PropertyFaq({
        required this.propertyName,
        required this.facilities,
        this.checkInTime,
        this.checkOutTime,
        this.importantInfo,
        super.key,
    });

    final String propertyName;
    final List<String> facilities;
    final String? checkInTime;
    final String? checkOutTime;
    final String? importantInfo;

    (String, String) _wording(AppLocalizations t, FaqEntry faq, String name) => switch (faq.key) {
        FaqKey.checkIn => (t.property_faq_checkInQuestion, t.property_faq_checkInAnswer(faq.value!)),
        FaqKey.checkOut => (t.property_faq_checkOutQuestion, t.property_faq_checkOutAnswer(faq.value!)),
        FaqKey.parking => (t.property_faq_parkingQuestion(name), t.property_faq_parkingAnswer(faq.value!)),
        FaqKey.wifi => (t.property_faq_wifiQuestion(name), t.property_faq_wifiAnswer),
        FaqKey.pool => (t.property_faq_poolQuestion(name), t.property_faq_poolAnswer(faq.value!)),
        FaqKey.restaurant => (t.property_faq_restaurantQuestion(name), t.property_faq_restaurantAnswer),
        FaqKey.important => (t.property_faq_importantQuestion, faq.verbatim!),
        FaqKey.fallbackCancellation => (t.property_faq_fallbackCancellationQuestion(name), t.property_faq_fallbackCancellationAnswer),
        FaqKey.fallbackPayment => (t.property_faq_fallbackPaymentQuestion(name), t.property_faq_fallbackPaymentAnswer),
        FaqKey.fallbackModification => (t.property_faq_fallbackModificationQuestion, t.property_faq_fallbackModificationAnswer),
    };

    @override
    Widget build(BuildContext context) {
        final name = propertyName.trim();
        // Most questions name the hotel; with no name they would ask "Does  have parking?".
        // V2 leaves the whole section out then, and so does this.
        if (name.isEmpty) return const SizedBox.shrink();

        final t = AppLocalizations.of(context)!;
        final skin = StaySkin.of(context);
        final faqs = propertyFaqs(
            checkInTime: checkInTime,
            checkOutTime: checkOutTime,
            facilities: facilities,
            importantInfo: importantInfo,
        );

        return Padding(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    Text(t.property_faq_title,
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: skin.title)),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: skin.hairline),
                    for (final faq in faqs)
                        _FaqItem(
                            question: _wording(t, faq, name).$1,
                            answer: _wording(t, faq, name).$2,
                            skin: skin,
                        ),
                ],
            ),
        );
    }
}

class _FaqItem extends StatefulWidget {
    const _FaqItem({required this.question, required this.answer, required this.skin});

    final String question;
    final String answer;
    final StaySkin skin;

    @override
    State<_FaqItem> createState() => _FaqItemState();
}

class _FaqItemState extends State<_FaqItem> {
    bool _open = false;

    @override
    Widget build(BuildContext context) {
        final skin = widget.skin;
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                Semantics(
                    button: true,
                    expanded: _open,
                    child: InkWell(
                        onTap: () => setState(() => _open = !_open),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Row(
                                children: [
                                    Expanded(
                                        child: Text(widget.question,
                                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: skin.title)),
                                    ),
                                    const SizedBox(width: 12),
                                    // The chevron's plate fills with the brand gradient while
                                    // open, as V2's does.
                                    AnimatedRotation(
                                        turns: _open ? 0.5 : 0,
                                        duration: const Duration(milliseconds: 200),
                                        child: Container(
                                            width: 32,
                                            height: 32,
                                            decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: _open ? null : skin.hairline,
                                                gradient: _open
                                                    ? const LinearGradient(colors: [TwPalette.blue600, TwPalette.cyan500])
                                                    : null,
                                            ),
                                            child: Icon(Icons.keyboard_arrow_down_rounded,
                                                size: 20, color: _open ? Colors.white : skin.title),
                                        ),
                                    ),
                                ],
                            ),
                        ),
                    ),
                ),
                AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    alignment: Alignment.topCenter,
                    child: _open
                        ? Padding(
                            padding: const EdgeInsets.only(right: 44, bottom: 18),
                            child: Text(widget.answer,
                                style: TextStyle(fontSize: 15, height: 1.5, color: skin.muted)),
                        )
                        : const SizedBox(width: double.infinity),
                ),
                Divider(height: 1, color: skin.hairline),
            ],
        );
    }
}
