import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:cheapest_go_mobile/features/hotels/components/stay_chrome.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';

/// What a person has asked to see, and in what order.
///
/// V2's `HotelFiltersState`, field for field: the sort, the star categories, and the price
/// bounds. The bounds are open rather than zeroed — a concrete 0 would read as a deliberate
/// filter the moment the cheapest stay costs more than nothing.
class StayFilters {
    const StayFilters({
        this.sort = StaySort.recommended,
        this.stars = const {},
        this.nearby = false,
        this.minPrice = double.negativeInfinity,
        this.maxPrice = double.infinity,
    });

    final StaySort sort;
    final Set<int> stars;
    final bool nearby;
    final double minPrice;
    final double maxPrice;

    /// Whether anything is narrowing the results. The sort is not a filter: it changes the
    /// order, not the set.
    bool narrowedWithin(double floor, double ceiling) =>
        stars.isNotEmpty || minPrice > floor || maxPrice < ceiling;

    StayFilters copyWith({StaySort? sort, Set<int>? stars, bool? nearby, double? minPrice, double? maxPrice}) =>
        StayFilters(
            sort: sort ?? this.sort,
            stars: stars ?? this.stars,
            nearby: nearby ?? this.nearby,
            minPrice: minPrice ?? this.minPrice,
            maxPrice: maxPrice ?? this.maxPrice,
        );
}

/// The filter sheet: V2's panel, as a sheet because that is where a phone puts it.
class StayFiltersSheet extends StatefulWidget {
    const StayFiltersSheet({
        required this.filters,
        required this.priceFloor,
        required this.priceCeiling,
        required this.matching,
        this.offerNearby = false,
        this.currency = 'USD',
        super.key,
    });

    final StayFilters filters;

    /// What the prices are in, for the symbol beside the typed price fields.
    final String currency;
    final bool offerNearby;

    /// The cheapest and dearest stay found, which is what the price slider spans. V2 only
    /// knows these once results have streamed, and so does this.
    final double priceFloor;
    final double priceCeiling;

    /// How many stays the current choice leaves, recounted as it changes.
    final int Function(StayFilters) matching;

    @override
    State<StayFiltersSheet> createState() => _StayFiltersSheetState();
}

class _StayFiltersSheetState extends State<StayFiltersSheet> {
    late StayFilters _draft = widget.filters;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final skin = StaySkin.of(context);
        final floor = widget.priceFloor;
        final ceiling = widget.priceCeiling;
        final low = _draft.minPrice.isFinite ? _draft.minPrice.clamp(floor, ceiling) : floor;
        final high = _draft.maxPrice.isFinite ? _draft.maxPrice.clamp(floor, ceiling) : ceiling;

        return SafeArea(
            top: false,
            child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        Center(
                            child: Container(
                                width: 40,
                                height: 4,
                                decoration: BoxDecoration(
                                    color: skin.hairline,
                                    borderRadius: BorderRadius.circular(999),
                                ),
                            ),
                        ),
                        const SizedBox(height: 18),
                        // V2's header: the panel's name, and Reset once anything is chosen.
                        Row(
                            children: [
                                Icon(Icons.tune_rounded, size: 18, color: skin.title),
                                const SizedBox(width: 10),
                                Text(t.flights_results_filters,
                                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: skin.title)),
                                const Spacer(),
                                if (_draft.sort != StaySort.recommended || _draft.narrowedWithin(floor, ceiling))
                                    TextButton(
                                        onPressed: () => setState(() => _draft = StayFilters(nearby: _draft.nearby)),
                                        child: Text(t.hotels_filters_reset),
                                    ),
                            ],
                        ),
                        const SizedBox(height: 8),
                        if (widget.offerNearby)
                            SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: Text(t.search_v2_includeNearbyCities),
                                value: _draft.nearby,
                                onChanged: (value) => setState(() => _draft = _draft.copyWith(nearby: value)),
                            ),
                        _Heading(AppLocalizations.of(context)!.flights_filtersPanel_sortBy, skin: skin),
                        const SizedBox(height: 10),
                        // The five V2 offers, in V2's order.
                        Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                                for (final option in StaySort.values)
                                    _Chip(
                                        label: option.labelIn(AppLocalizations.of(context)!),
                                        selected: _draft.sort == option,
                                        skin: skin,
                                        onTap: () => setState(() => _draft = _draft.copyWith(sort: option)),
                                    ),
                            ],
                        ),
                        const SizedBox(height: 22),
                        _Heading('Star Rating', skin: skin),
                        const SizedBox(height: 10),
                        Wrap(
                            spacing: 8,
                            children: [
                                for (final star in [5, 4, 3, 2, 1])
                                    _Chip(
                                        label: t.search_results_starSuffix(star),
                                        selected: _draft.stars.contains(star),
                                        skin: skin,
                                        onTap: () => setState(() {
                                            final next = Set<int>.of(_draft.stars);
                                            next.contains(star) ? next.remove(star) : next.add(star);
                                            _draft = _draft.copyWith(stars: next);
                                        }),
                                    ),
                            ],
                        ),
                        if (ceiling > floor) ...[
                            const SizedBox(height: 22),
                            _Heading(t.hotels_filters_adjustPrice, skin: skin),
                            RangeSlider(
                                values: RangeValues(low.toDouble(), high.toDouble()),
                                min: floor,
                                max: ceiling,
                                onChanged: (v) => setState(() => _draft = _draft.copyWith(
                                    minPrice: v.start,
                                    maxPrice: v.end,
                                )),
                            ),
                            // The same two ends, typed: for a budget a person already has.
                            StayPriceFields(
                                low: low.toDouble(),
                                high: high.toDouble(),
                                symbol: NumberFormat.simpleCurrency(name: widget.currency).currencySymbol,
                                // A value past either end is accepted and held to the range,
                                // as the slider holds it.
                                onChanged: (lo, hi) => setState(() => _draft = _draft.copyWith(
                                    minPrice: lo.clamp(floor, ceiling),
                                    maxPrice: hi.clamp(floor, ceiling),
                                )),
                            ),
                        ],
                        const SizedBox(height: 18),
                        Row(
                            children: [
                                TextButton(
                                    onPressed: () => setState(() => _draft = const StayFilters()),
                                    child: Text(t.hotels_filters_clear),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () => Navigator.of(context).pop(_draft),
                                    child: Text(_draft.nearby == widget.filters.nearby
                                        ? t.search_v2_staysCount(widget.matching(_draft)) : t.landing_search_submit),
                                  ),
                                ),
                            ],
                        ),
                    ],
                ),
            ),
        );
    }
}

class _Heading extends StatelessWidget {
    const _Heading(this.text, {required this.skin});

    final String text;
    final StaySkin skin;

    @override
    Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: skin.title),
    );
}

class _Chip extends StatelessWidget {
    const _Chip({required this.label, required this.selected, required this.skin, required this.onTap});

    final String label;
    final bool selected;
    final StaySkin skin;
    final VoidCallback onTap;

    @override
    Widget build(BuildContext context) {
        return Material(
            color: selected ? skin.chipBg : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: selected ? Colors.transparent : skin.hairline),
                    ),
                    child: Text(
                        label,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: selected ? skin.chipText : skin.title,
                        ),
                    ),
                ),
            ),
        );
    }
}

/// V2's `PriceRangeFields`: the slider's two ends as fields.
///
/// Digits only. A field applies itself once typing pauses, on Done, or on leaving it — never
/// on each keystroke, which would judge the `3` on its way to `300` against the minimum. A
/// field that cannot be used keeps what was typed and says why, and the range stays as it was.
class StayPriceFields extends StatefulWidget {
    const StayPriceFields({
        required this.low,
        required this.high,
        required this.symbol,
        required this.onChanged,
        super.key,
    });

    final double low;
    final double high;
    final String symbol;
    final void Function(double low, double high) onChanged;

    /// How long typing pauses before a field applies itself, as V2's `PRICE_FIELD_SETTLE_MS`.
    static const settle = Duration(milliseconds: 600);

    @override
    State<StayPriceFields> createState() => _StayPriceFieldsState();
}

enum _Side { low, high }

class _StayPriceFieldsState extends State<StayPriceFields> {
    late final _lowText = TextEditingController(text: _shown(widget.low));
    late final _highText = TextEditingController(text: _shown(widget.high));
    final _lowFocus = FocusNode();
    final _highFocus = FocusNode();
    Timer? _timer;

    /// Which field cannot be used, and whether because it is empty (else: out of order).
    ({_Side side, bool empty})? _problem;

    static String _shown(double v) => v.round().toString();

    @override
    void initState() {
        super.initState();
        _lowFocus.addListener(() { if (!_lowFocus.hasFocus) _commit(_Side.low); });
        _highFocus.addListener(() { if (!_highFocus.hasFocus) _commit(_Side.high); });
    }

    /// Follows the slider and Reset, except in a field being typed in or one showing an error.
    @override
    void didUpdateWidget(StayPriceFields old) {
        super.didUpdateWidget(old);
        if (!_lowFocus.hasFocus && _problem?.side != _Side.low) _lowText.text = _shown(widget.low);
        if (!_highFocus.hasFocus && _problem?.side != _Side.high) _highText.text = _shown(widget.high);
    }

    @override
    void dispose() {
        _timer?.cancel();
        _lowText.dispose();
        _highText.dispose();
        _lowFocus.dispose();
        _highFocus.dispose();
        super.dispose();
    }

    void _commit(_Side side) {
        _timer?.cancel();
        if (!mounted) return;
        final text = (side == _Side.low ? _lowText : _highText).text;
        if (text.isEmpty) return setState(() => _problem = (side: side, empty: true));
        final value = double.parse(text);
        if (side == _Side.low ? value > widget.high : value < widget.low) {
            return setState(() => _problem = (side: side, empty: false));
        }
        setState(() => _problem = null);
        side == _Side.low ? widget.onChanged(value, widget.high) : widget.onChanged(widget.low, value);
    }

    void _typed(_Side side) {
        if (_problem?.side == side) setState(() => _problem = null);
        _timer?.cancel();
        _timer = Timer(StayPriceFields.settle, () => _commit(side));
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final skin = StaySkin.of(context);
        final problem = _problem;
        final message = problem == null
            ? null
            : problem.empty
                ? t.hotels_filters_priceEmpty
                : problem.side == _Side.low ? t.hotels_filters_priceMinAboveMax : t.hotels_filters_priceMaxBelowMin;

        Widget field(_Side side) {
            final low = side == _Side.low;
            return Expanded(
                child: Semantics(
                    label: low ? t.hotels_filters_minPerNight : t.hotels_filters_maxPerNight,
                    child: TextField(
                        controller: low ? _lowText : _highText,
                        focusNode: low ? _lowFocus : _highFocus,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            // No leading zeros, as V2 strips them.
                            TextInputFormatter.withFunction((_, v) {
                                final text = v.text.replaceFirst(RegExp(r'^0+(?=\d)'), '');
                                return v.copyWith(text: text, selection: TextSelection.collapsed(offset: text.length));
                            }),
                        ],
                        style: TextStyle(fontSize: 16, color: skin.title, fontFeatures: const [FontFeature.tabularFigures()]),
                        decoration: InputDecoration(
                            isDense: true,
                            labelText: low ? t.hotels_filters_min : t.hotels_filters_max,
                            prefixText: '${widget.symbol} ',
                            errorText: problem?.side == side ? '' : null,
                            errorStyle: const TextStyle(height: 0, fontSize: 0),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onChanged: (_) => _typed(side),
                        onSubmitted: (_) => _commit(side),
                    ),
                ),
            );
        }

        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                const SizedBox(height: 8),
                Row(
                    children: [
                        field(_Side.low),
                        Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text('–', style: TextStyle(fontSize: 15, color: skin.title)),
                        ),
                        field(_Side.high),
                    ],
                ),
                Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                        message ?? '',
                        style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.error),
                    ),
                ),
            ],
        );
    }
}
