import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:cheapest_go_mobile/features/golf/api/golf_api.dart';
import 'package:cheapest_go_mobile/features/golf/components/golf_kit.dart';
import 'package:cheapest_go_mobile/features/golf/lib/golf_rules.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/components/app_buttons.dart';
import 'package:cheapest_go_mobile/shared/components/skeleton.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';
import 'package:cheapest_go_mobile/shared/utils/format.dart';

/// "Book a tee time": how many are playing, the days, and that day's times, priced all-in per
/// player. V2's `tee-time-picker.tsx`.
///
/// The total under a picked time comes from the same quote the checkout charges, not from
/// multiplying the per-player figure, which rounding would put a unit out.
class TeeTimePicker extends StatefulWidget {
    const TeeTimePicker({
        required this.course,
        required this.onBook,
        required this.onAskTeam,
        this.date,
        this.players = 2,
        this.onSelection,
        super.key,
    });

    final Course course;
    final void Function(String teeTimeId, {required int players, required String date}) onBook;
    final AskTeam onAskTeam;
    final String? date;
    final int players;

    /// Told the day on show and the party, so the page can offer the rest of the trip around them.
    final void Function(String? date, int players)? onSelection;

    @override
    State<TeeTimePicker> createState() => _TeeTimePickerState();
}

class _TeeTimePickerState extends State<TeeTimePicker> {
    late int _players = widget.players.clamp(1, golfParty.last);
    late String? _date = widget.date;
    TeeDay? _day;
    bool _loading = true;
    bool _failed = false;
    int _run = 0;

    String? _picked;
    TeeQuote? _quote;

    /// The picked time went while its total was being asked for.
    bool _gone = false;
    int _quoteRun = 0;

    @override
    void initState() {
        super.initState();
        unawaited(_load());
    }

    Future<void> _load() async {
        final run = ++_run;
        setState(() {
            _loading = true;
            _failed = false;
        });
        TeeDay? day;
        try {
            day = await golfApi.teeTimes(widget.course.slug, date: _date, players: _players);
        } catch (_) {
            // Said below the days.
        }
        if (!mounted || run != _run) return;
        setState(() {
            _loading = false;
            _failed = day == null;
            if (day == null) return;
            _day = day;
            // Once a day has been chosen for them, a change of party asks about that same day.
            _date = day.date;
            // A picked time that has gone, or is too small for this party, is let go.
            final kept = day.times.any((x) => x.id == _picked && x.bookableFor(_players));
            if (!kept) _picked = null;
        });
        if (day != null) widget.onSelection?.call(day.date, _players);
        if (_picked != null) unawaited(_price());
    }

    Future<void> _price() async {
        final id = _picked;
        final run = ++_quoteRun;
        setState(() {
            _quote = null;
            _gone = false;
        });
        if (id == null) return;
        TeeQuote? quote;
        try {
            quote = await golfApi.quote(id, players: _players);
        } catch (_) {
            // Said under the times.
        }
        if (!mounted || run != _quoteRun) return;
        setState(() {
            _quote = quote;
            _gone = quote == null;
        });
    }

    void _pickDay(String date) {
        _date = date;
        _picked = null;
        unawaited(_load());
    }

    void _pickTime(TeeTime time) {
        _picked = _picked == time.id ? null : time.id;
        unawaited(_price());
    }

    String _dayLabel(String date) => DateFormat.MMMEd(Intl.defaultLocale).format(courseDate(date));

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final day = _day;
        final muted = TextStyle(fontSize: 13, height: 1.4, color: c.textMuted);
        final same = day == null ? null : commonPrice(day.times, _players);

        return GolfPanel(
            title: t.golf_teeTimes_title,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    Row(
                        children: [
                            Expanded(child: Text(t.golf_teeTimes_players, style: TextStyle(color: c.textSecondary))),
                            for (final n in golfParty)
                                Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: _Choice(
                                        label: '$n',
                                        semantics: playersText(t, n),
                                        selected: n == _players,
                                        width: 40,
                                        onTap: () {
                                            if (n == _players) return;
                                            _players = n;
                                            unawaited(_load());
                                        },
                                    ),
                                ),
                        ],
                    ),
                    if (day != null) ...[const SizedBox(height: 14), _days(t, day)],
                    const SizedBox(height: 14),
                    if (_loading)
                        const Skeleton(height: 96, borderRadius: 12)
                    else if (_failed) ...[
                        Text(t.golf_teeTimes_loadError, style: muted),
                        Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(onPressed: _load, child: Text(t.golf_retry)),
                        ),
                    ] else if (day!.times.isEmpty)
                        ..._none(t, day, muted)
                    else ...[
                        Text(
                            counted(
                                same == null
                                    ? t.golf_teeTimes_priceNote(_players)
                                    : t.golf_teeTimes_onePrice(_players, golfMoney(same.perPlayer!, same.currency!)),
                                _players,
                            ),
                            style: muted,
                        ),
                        ..._times(t, day.times, showPrices: same == null),
                        ..._chosen(t, day, muted),
                    ],
                ],
            ),
        );
    }

    /// A row of days. One with no tee times keeps its place in the week but cannot be picked.
    Widget _days(AppLocalizations t, TeeDay day) {
        final c = context.colors;
        final open = day.openDates;
        return SizedBox(
            height: 76,
            child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                    for (final date in eachDay(day.firstDate, day.lastDate))
                        Builder(builder: (context) {
                            final d = courseDate(date);
                            final chosen = date == _date;
                            final has = open == null || open.contains(date);
                            final ink = chosen ? Colors.white : c.textPrimary;
                            return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Opacity(
                                    opacity: chosen || has ? 1 : 0.4,
                                    child: Semantics(
                                        button: true,
                                        selected: chosen,
                                        enabled: chosen || has,
                                        label: has
                                            ? DateFormat.yMMMMd(Intl.defaultLocale).format(d)
                                            : '${DateFormat.yMMMMd(Intl.defaultLocale).format(d)}, '
                                                '${t.golf_teeTimes_noTimesThatDay}',
                                        excludeSemantics: true,
                                        child: InkWell(
                                            key: ValueKey('day-$date'),
                                            borderRadius: BorderRadius.circular(12),
                                            onTap: chosen || !has ? null : () => _pickDay(date),
                                            child: Ink(
                                                width: 54,
                                                decoration: BoxDecoration(
                                                    gradient: chosen ? kBrandGradient : null,
                                                    borderRadius: BorderRadius.circular(12),
                                                    border: chosen ? null : Border.all(color: c.border),
                                                ),
                                                child: Column(
                                                    mainAxisAlignment: MainAxisAlignment.center,
                                                    children: [
                                                        Text(
                                                            DateFormat.E(Intl.defaultLocale).format(d),
                                                            style: TextStyle(fontSize: 11, color: chosen ? ink : c.textMuted),
                                                        ),
                                                        Text(
                                                            '${d.day}',
                                                            style: TextStyle(
                                                                fontSize: 17,
                                                                fontWeight: FontWeight.w700,
                                                                color: ink,
                                                            ),
                                                        ),
                                                        Text(
                                                            DateFormat.MMM(Intl.defaultLocale).format(d),
                                                            style: TextStyle(fontSize: 11, color: chosen ? ink : c.textMuted),
                                                        ),
                                                    ],
                                                ),
                                            ),
                                        ),
                                    ),
                                ),
                            );
                        }),
                ],
            ),
        );
    }

    List<Widget> _none(AppLocalizations t, TeeDay day, TextStyle muted) {
        final open = day.openDates;
        final next = open?.where((d) => d.compareTo(day.date) > 0).firstOrNull;
        return [
            Text(open != null && open.isEmpty ? t.golf_teeTimes_noneListed : t.golf_teeTimes_none, style: muted),
            if (next != null)
                Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                        onPressed: () => _pickDay(next),
                        child: Text(t.golf_teeTimes_nextOpen(_dayLabel(next))),
                    ),
                ),
            const SizedBox(height: 8),
            // The team can still ask the course: the chat opens with the course, day and party in it.
            Text(t.golf_teeTimes_requestLead, style: muted),
            const SizedBox(height: 8),
            AppSecondaryButton(
                label: t.golf_teeTimes_request,
                onPressed: () => widget.onAskTeam(counted(
                    t.golf_teeTimes_requestDraft(_players, widget.course.name, _dayLabel(day.date)),
                    _players,
                )),
            ),
        ];
    }

    List<Widget> _times(AppLocalizations t, List<TeeTime> times, {required bool showPrices}) {
        final c = context.colors;
        final cheapest = lowestPriced(times, _players);
        return [
            for (final period in TeePeriod.values)
                if (times.any((x) => periodOf(x.localTime) == period)) ...[
                    const SizedBox(height: 14),
                    Text(
                        switch (period) {
                            TeePeriod.morning => t.golf_teeTimes_period_morning,
                            TeePeriod.afternoon => t.golf_teeTimes_period_afternoon,
                            TeePeriod.twilight => t.golf_teeTimes_period_twilight,
                        },
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textMuted),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                            for (final x in times.where((x) => periodOf(x.localTime) == period))
                                _Choice(
                                    label: formatTeeTime(x.localTime),
                                    // A price only where the times differ in price.
                                    note: [
                                        if (x.perPlayer == null) t.golf_teeTimes_priceOnRequest
                                        else if (showPrices) golfMoney(x.perPlayer!, x.currency!),
                                        if (x.bookableFor(_players) && x.spotsLeft <= 2)
                                            t.golf_teeTimes_spotsLeft(x.spotsLeft),
                                    ].join(' · '),
                                    semantics: cheapest.contains(x.id) ? t.golf_teeTimes_lowest : null,
                                    highlighted: cheapest.contains(x.id),
                                    selected: x.id == _picked,
                                    onTap: x.bookableFor(_players) ? () => _pickTime(x) : null,
                                ),
                        ],
                    ),
                ],
        ];
    }

    List<Widget> _chosen(AppLocalizations t, TeeDay day, TextStyle muted) {
        final c = context.colors;
        final picked = day.times.where((x) => x.id == _picked).firstOrNull;
        if (picked == null) return [const SizedBox(height: 14), Text(t.golf_teeTimes_pickHint, style: muted)];
        final quote = _quote;
        final until = quote?.freeCancelUntil;
        final cancelBy = until != null && until.isAfter(DateTime.now()) ? roundClock(until, quote!.course.timezone) : null;
        return [
            Divider(height: 32, color: c.border),
            Text(
                counted(
                    t.golf_teeTimes_summary(_players, _dayLabel(day.date), formatTeeTime(picked.localTime)),
                    _players,
                ),
                style: TextStyle(fontWeight: FontWeight.w600, color: c.textPrimary),
            ),
            const SizedBox(height: 4),
            if (_gone)
                Text(t.golf_teeTimes_justGone, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.error))
            else ...[
                Row(
                    children: [
                        Expanded(child: Text(t.golf_teeTimes_total, style: muted)),
                        if (quote == null)
                            const Skeleton(width: 80, height: 20)
                        else
                            Text(
                                golfMoney(quote.price.total, quote.price.currency),
                                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.textPrimary),
                            ),
                    ],
                ),
                const SizedBox(height: 4),
                Text(t.golf_teeTimes_chargedAfter, style: muted),
                if (cancelBy != null) Text(t.golf_teeTimes_freeCancelBy(cancelBy.date, cancelBy.time), style: muted),
                const SizedBox(height: 14),
                AppGradientButton(
                    label: t.golf_teeTimes_book,
                    onPressed: quote == null
                        ? null
                        : () => widget.onBook(picked.id, players: _players, date: day.date),
                ),
            ],
        ];
    }
}

/// A pill to choose: a party size, or a time with what sets it apart.
class _Choice extends StatelessWidget {
    const _Choice({
        required this.label,
        required this.selected,
        required this.onTap,
        this.note = '',
        this.semantics,
        this.highlighted = false,
        this.width,
    });

    final String label;
    final String note;
    final String? semantics;
    final bool selected;
    final bool highlighted;
    final double? width;

    /// Null when it is shown but cannot be had.
    final VoidCallback? onTap;

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        const green = Color(0xFF16A34A);
        return Semantics(
            button: true,
            selected: selected,
            enabled: onTap != null,
            label: semantics,
            child: Opacity(
                opacity: onTap == null ? 0.45 : 1,
                child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: onTap,
                    child: Ink(
                        width: width,
                        height: 40,
                        padding: EdgeInsets.symmetric(horizontal: width == null ? 14 : 0),
                        decoration: BoxDecoration(
                            gradient: selected ? kBrandGradient : null,
                            borderRadius: BorderRadius.circular(999),
                            border: selected ? null : Border.all(color: highlighted ? green : c.border),
                        ),
                        child: Center(
                            widthFactor: width == null ? 1 : null,
                            child: Text.rich(
                                TextSpan(
                                    text: label,
                                    children: [
                                        if (note.isNotEmpty)
                                            TextSpan(
                                                text: '  $note',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w500,
                                                    color: selected ? Colors.white : highlighted ? green : c.textMuted,
                                                ),
                                            ),
                                    ],
                                ),
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: selected ? Colors.white : c.textPrimary,
                                ),
                            ),
                        ),
                    ),
                ),
            ),
        );
    }
}
