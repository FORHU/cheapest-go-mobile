import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cheapest_go_mobile/features/hotels/api/deals_api.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_chrome.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/stores/trip_search_store.dart';
import 'package:cheapest_go_mobile/shared/stores/ui_store.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';
import 'package:cheapest_go_mobile/shared/utils/currency.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// **Today's Best Hotel Deals** — V2's `/deals` (`deals-view.tsx`): a badge, a heading, a line
/// under it, and the promoted stays api-v2 holds, newest first.
///
/// Each one opens its property page. Where the deal was priced for dates still ahead, the page
/// opens on those dates, since that is the stay the price is for.
class DealsView extends StatefulWidget {
    const DealsView({super.key});

    @override
    State<DealsView> createState() => _DealsViewState();
}

class _DealsViewState extends State<DealsView> {
    List<HotelDeal>? _deals;
    bool _failed = false;

    @override
    void initState() {
        super.initState();
        _load();
    }

    Future<void> _load() async {
        setState(() {
            _deals = null;
            _failed = false;
        });
        try {
            final deals = await dealsApi.list();
            if (mounted) setState(() => _deals = deals);
        } catch (_) {
            if (mounted) setState(() => _failed = true);
        }
    }

    void _open(HotelDeal deal) {
        final checkIn = deal.checkIn;
        final checkOut = deal.checkOut;
        final today = DateUtils.dateOnly(DateTime.now());
        if (checkIn != null && checkOut != null && !checkIn.isBefore(today) && checkOut.isAfter(checkIn)) {
            tripSearchStore.setDates(checkIn, checkOut);
        }
        context.push('/hotel/${Uri.encodeComponent(deal.hotelCode)}');
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final skin = StaySkin.of(context);
        final deals = _deals;

        return Scaffold(
            backgroundColor: skin.surface,
            appBar: AppBar(backgroundColor: skin.surface, surfaceTintColor: Colors.transparent),
            body: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    children: [
                        Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(color: TwPalette.amber100, borderRadius: BorderRadius.circular(999)),
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                        const Icon(Icons.sell_outlined, size: 12, color: TwPalette.amber700),
                                        const SizedBox(width: 6),
                                        Text(t.deals_limitedTime,
                                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: TwPalette.amber700)),
                                    ],
                                ),
                            ),
                        ),
                        const SizedBox(height: 10),
                        Text(t.deals_todaysBest, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: skin.title)),
                        const SizedBox(height: 6),
                        Text(t.deals_subtitle, style: TextStyle(fontSize: 14, color: skin.muted)),
                        const SizedBox(height: 24),
                        if (_failed)
                            _State(icon: Icons.hotel_outlined, title: t.deals_loadError, action: (t.common_retry, _load))
                        else if (deals == null)
                            const Padding(padding: EdgeInsets.symmetric(vertical: 48), child: Center(child: CircularProgressIndicator()))
                        else if (deals.isEmpty)
                            _State(icon: Icons.sell_outlined, title: t.deals_emptyTitle, body: t.deals_emptyBody)
                        else
                            for (final deal in deals) ...[
                                _DealCard(deal: deal, onOpen: () => _open(deal)),
                                const SizedBox(height: 12),
                            ],
                    ],
                ),
            ),
        );
    }
}

class _DealCard extends StatelessWidget {
    const _DealCard({required this.deal, required this.onOpen});

    final HotelDeal deal;
    final VoidCallback onOpen;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final skin = StaySkin.of(context);
        final currency = uiSettingsStore.displayCurrency;
        final shown = exchangeRates.convertForDisplay(deal.price, deal.currency, currency);
        final was = deal.originalPrice == null
            ? null
            : exchangeRates.convertForDisplay(deal.originalPrice!, deal.currency, currency);
        final tag = deal.discountTag ?? (deal.discountPct == null ? null : '-${deal.discountPct}%');

        return Material(
            color: skin.surface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: onOpen,
                child: Container(
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: skin.hairline),
                    ),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            SizedBox(
                                width: 110,
                                height: 120,
                                child: deal.imageUrl == null
                                    ? ColoredBox(color: skin.imageBg, child: Icon(Icons.hotel_outlined, color: skin.muted))
                                    : CachedNetworkImage(imageUrl: deal.imageUrl!, fit: BoxFit.cover,
                                        errorWidget: (_, _, _) => ColoredBox(color: skin.imageBg)),
                            ),
                            Expanded(
                                child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            if (tag != null)
                                                Padding(
                                                    padding: const EdgeInsets.only(bottom: 4),
                                                    child: Text(tag,
                                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: TwPalette.rose600)),
                                                ),
                                            Text(deal.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: skin.title)),
                                            if (deal.location.isNotEmpty)
                                                Text(deal.location, maxLines: 1, overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(fontSize: 12, color: skin.muted)),
                                            if (deal.stars != null || deal.rating != null)
                                                Padding(
                                                    padding: const EdgeInsets.only(top: 4),
                                                    child: Text(
                                                        [
                                                            if (deal.stars != null) t.search_results_starSuffix(deal.stars!),
                                                            if (deal.rating != null) deal.rating!.toStringAsFixed(1),
                                                        ].join(' · '),
                                                        style: TextStyle(fontSize: 12, color: skin.muted),
                                                    ),
                                                ),
                                            const SizedBox(height: 8),
                                            Row(
                                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                                textBaseline: TextBaseline.alphabetic,
                                                children: [
                                                    if (was != null && was.currency == shown.currency) ...[
                                                        Text(formatMoney(was.amount, was.currency),
                                                            style: TextStyle(fontSize: 12, color: skin.muted, decoration: TextDecoration.lineThrough)),
                                                        const SizedBox(width: 6),
                                                    ],
                                                    Text(formatMoney(shown.amount, shown.currency),
                                                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: skin.title)),
                                                    Text(t.hotels_perNight, style: TextStyle(fontSize: 12, color: skin.muted)),
                                                ],
                                            ),
                                        ],
                                    ),
                                ),
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}

class _State extends StatelessWidget {
    const _State({required this.icon, required this.title, this.body, this.action});

    final IconData icon;
    final String title;
    final String? body;
    final (String, VoidCallback)? action;

    @override
    Widget build(BuildContext context) {
        final skin = StaySkin.of(context);
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
                children: [
                    Icon(icon, size: 32, color: skin.muted),
                    const SizedBox(height: 12),
                    Text(title, textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: skin.title)),
                    if (body != null) ...[
                        const SizedBox(height: 4),
                        Text(body!, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: skin.muted)),
                    ],
                    if (action case (final label, final onPressed)) ...[
                        const SizedBox(height: 12),
                        TextButton(onPressed: onPressed, child: Text(label)),
                    ],
                ],
            ),
        );
    }
}
