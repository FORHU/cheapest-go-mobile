import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/recommendations/recommendations_api.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// "Picked for your trip" — V2's `TripRecommendations`: the page's request in, a row of picks
/// out, scrolling sideways as V2's does on a phone.
///
/// Draws nothing at all while the picks are coming, when the recommender is off or failed, or
/// when every pick is one this page cannot act on. Pages pass a null [request] until their own
/// results are in.
class RecommendationsStrip extends StatefulWidget {
    const RecommendationsStrip({
        required this.request,
        this.onHotel,
        this.onFlight,
        this.padding = EdgeInsets.zero,
        super.key,
    });

    final Map<String, dynamic>? request;

    /// Where one of our own stays leads. Absent on a page with nowhere to send it, which
    /// leaves hotel picks out.
    final ValueChanged<String>? onHotel;

    /// What picking one of our own fares does: the page's own select. Absent elsewhere.
    final ValueChanged<String>? onFlight;
    final EdgeInsets padding;

    @override
    State<RecommendationsStrip> createState() => _RecommendationsStripState();
}

class _RecommendationsStripState extends State<RecommendationsStrip> {
    List<RecommendedPick> _picks = const [];
    String? _asked;

    @override
    void initState() {
        super.initState();
        _load();
    }

    @override
    void didUpdateWidget(RecommendationsStrip old) {
        super.didUpdateWidget(old);
        _load();
    }

    /// Keyed on the body itself, so a rebuild that makes an equal request asks nothing.
    Future<void> _load() async {
        final request = widget.request;
        final key = request == null ? null : jsonEncode(request);
        if (key == _asked) return;
        _asked = key;
        if (request == null) return;
        final picks = await recommendationsApi.fetch(request);
        if (mounted && key == _asked) setState(() => _picks = picks);
    }

    bool _canShow(RecommendedPick p) => switch (p.target) {
        HotelTarget() => widget.onHotel != null,
        FlightTarget() => widget.onFlight != null,
        ExternalTarget() => true,
    };

    @override
    Widget build(BuildContext context) {
        final shown = _picks.where(_canShow).toList();
        if (widget.request == null || shown.isEmpty) return const SizedBox.shrink();
        final t = AppLocalizations.of(context)!;
        final dark = Theme.of(context).brightness == Brightness.dark;

        return Padding(
            padding: widget.padding,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Row(
                        children: [
                            const Icon(Icons.auto_awesome_rounded, size: 16, color: TwPalette.amber500),
                            const SizedBox(width: 8),
                            Text(
                                t.recommendations_title,
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: dark ? Colors.white : TwPalette.slate900,
                                ),
                            ),
                        ],
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                        builder: (context, box) => SizedBox(
                            height: 236,
                            child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: shown.length,
                                separatorBuilder: (_, _) => const SizedBox(width: 12),
                                itemBuilder: (_, i) => SizedBox(
                                    width: box.maxWidth * 0.78,
                                    child: RecommendationCard(
                                        pick: shown[i],
                                        onHotel: widget.onHotel,
                                        onFlight: widget.onFlight,
                                    ),
                                ),
                            ),
                        ),
                    ),
                    if (shown.any((p) => p.sponsored))
                        Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                                t.recommendations_disclosure,
                                style: TextStyle(fontSize: 11, height: 1.35, color: dark ? Colors.white54 : TwPalette.slate500),
                            ),
                        ),
                ],
            ),
        );
    }
}

/// One pick. Ours and a partner's are told apart as V2 tells them: a partner's carries the
/// Sponsored badge and an outlined button that leaves the app, ours a filled one.
class RecommendationCard extends StatelessWidget {
    const RecommendationCard({required this.pick, this.onHotel, this.onFlight, super.key});

    final RecommendedPick pick;
    final ValueChanged<String>? onHotel;
    final ValueChanged<String>? onFlight;

    IconData get _icon => switch (pick.kind) {
        PickKind.hotel => Icons.bed_outlined,
        PickKind.flight => Icons.flight_rounded,
        PickKind.activity => Icons.confirmation_number_outlined,
        PickKind.esim => Icons.smartphone_rounded,
        PickKind.insurance => Icons.verified_user_outlined,
        PickKind.transfer => Icons.directions_car_outlined,
        PickKind.airportService => Icons.chair_outlined,
    };

    String _partnerLine(AppLocalizations t, String brand) => switch (pick.kind) {
        PickKind.hotel => t.recommendations_partnerLine_hotel(brand),
        PickKind.flight => t.recommendations_partnerLine_flight(brand),
        PickKind.activity => t.recommendations_partnerLine_activity(brand),
        PickKind.esim => t.recommendations_partnerLine_esim(brand),
        PickKind.insurance => t.recommendations_partnerLine_insurance(brand),
        PickKind.transfer => t.recommendations_partnerLine_transfer(brand),
        PickKind.airportService => t.recommendations_partnerLine_airport_service(brand),
    };

    /// 2026-12-31 → "31 Dec 2026", in the page's language. Null if malformed.
    static String? _day(String? day, String locale) {
        if (day == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day)) return null;
        final at = DateTime.tryParse(day);
        if (at == null) return null;
        return DateFormat.yMMMd(locale == 'en' ? 'en_GB' : locale).format(at);
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final locale = Localizations.localeOf(context).languageCode;
        final dark = Theme.of(context).brightness == Brightness.dark;
        final title = dark ? Colors.white : TwPalette.slate900;
        final body = dark ? Colors.white70 : TwPalette.slate600;
        final muted = dark ? Colors.white54 : TwPalette.slate500;

        final brand = pick.brand ?? pick.title;
        final deal = pick.dealEndsOn != null || pick.dealCode != null || pick.dealTerms != null;
        final line = pick.reason ?? (pick.partner && !deal ? _partnerLine(t, brand) : null);
        final ends = _day(pick.dealEndsOn, locale);
        final price = pick.price;
        final priceText = price == null
            ? null
            : switch (price.basis) {
                'nightly' => t.recommendations_price_nightly(formatMoney(price.amount, price.currency)),
                'from' => t.recommendations_price_from(formatMoney(price.amount, price.currency)),
                _ => t.recommendations_price_total(formatMoney(price.amount, price.currency)),
            };

        final Widget action = switch (pick.target) {
            HotelTarget(:final hotelId) => FilledButton(
                onPressed: () => onHotel?.call(hotelId),
                style: _own(dark),
                child: Text(t.recommendations_cta_hotel),
            ),
            FlightTarget(:final offerId) => FilledButton(
                onPressed: () => onFlight?.call(offerId),
                style: _own(dark),
                child: Text(t.recommendations_cta_flight),
            ),
            ExternalTarget(:final url) => OutlinedButton.icon(
                onPressed: () => launchUrl(url, mode: LaunchMode.externalApplication),
                style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: title,
                    side: BorderSide(color: dark ? Colors.white24 : TwPalette.slate300),
                    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.north_east_rounded, size: 14),
                label: Text(t.recommendations_cta_partner(brand)),
            ),
        };

        return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: dark ? TwPalette.slate900 : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: dark ? Colors.white12 : TwPalette.slate200),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Row(
                        children: [
                            CircleAvatar(
                                radius: 16,
                                backgroundColor: dark ? Colors.white10 : TwPalette.slate100,
                                child: Icon(_icon, size: 16, color: dark ? Colors.white70 : TwPalette.slate700),
                            ),
                            const Spacer(),
                            if (pick.sponsored)
                                Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                        color: dark ? const Color(0x26FBBF24) : TwPalette.amber100,
                                        borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                        t.recommendations_sponsored.toUpperCase(),
                                        style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 0.5,
                                            color: dark ? TwPalette.amber300 : TwPalette.amber800,
                                        ),
                                    ),
                                ),
                        ],
                    ),
                    const SizedBox(height: 10),
                    Text(pick.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: title)),
                    if (line != null) ...[
                        const SizedBox(height: 4),
                        Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: body)),
                    ],
                    if (ends != null || pick.dealTerms != null) ...[
                        const SizedBox(height: 4),
                        Text(
                            [if (ends != null) t.recommendations_deal_ends(ends), ?pick.dealTerms].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: muted),
                        ),
                    ],
                    if (pick.dealCode case final code?) _DealCode(code: code, dark: dark),
                    if (priceText != null) ...[
                        const SizedBox(height: 6),
                        Text(priceText, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: title)),
                    ],
                    if (price?.basis == 'from')
                        Text(t.recommendations_fromHint, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: muted)),
                    const Spacer(),
                    action,
                ],
            ),
        );
    }

    ButtonStyle _own(bool dark) => FilledButton.styleFrom(
        visualDensity: VisualDensity.compact,
        backgroundColor: dark ? Colors.white : TwPalette.slate900,
        foregroundColor: dark ? TwPalette.slate900 : Colors.white,
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    );
}

/// A deal's code, and Copy beside it.
class _DealCode extends StatefulWidget {
    const _DealCode({required this.code, required this.dark});

    final String code;
    final bool dark;

    @override
    State<_DealCode> createState() => _DealCodeState();
}

class _DealCodeState extends State<_DealCode> {
    bool _copied = false;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final dark = widget.dark;
        return Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: dark ? Colors.white24 : TwPalette.slate300),
            ),
            child: Row(
                children: [
                    Text(t.recommendations_deal_code, style: TextStyle(fontSize: 11, color: dark ? Colors.white54 : TwPalette.slate500)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: SelectableText(widget.code, maxLines: 1,
                            style: TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.w600,
                                color: dark ? Colors.white : TwPalette.slate900)),
                    ),
                    TextButton(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: EdgeInsets.zero, minimumSize: const Size(40, 28)),
                        onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: widget.code));
                            if (!mounted) return;
                            setState(() => _copied = true);
                            Future.delayed(const Duration(seconds: 2), () { if (mounted) setState(() => _copied = false); });
                        },
                        child: Text(_copied ? t.recommendations_deal_copied : t.recommendations_deal_copy,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                ],
            ),
        );
    }
}
