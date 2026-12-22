import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cheapest_go_mobile/features/home/api/featured_stays_api.dart';
import 'package:cheapest_go_mobile/features/home/components/stage_chrome.dart';
import 'package:cheapest_go_mobile/features/home/components/step_parts.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/lib/env.dart' show brandCurrency;
import 'package:cheapest_go_mobile/shared/search/destinations_api.dart';
import 'package:cheapest_go_mobile/shared/search/popular_airports.dart';
import 'package:cheapest_go_mobile/shared/search/recent_destinations.dart';
import 'package:cheapest_go_mobile/shared/stores/trip_search_store.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_scale.dart';
import 'package:cheapest_go_mobile/shared/utils/currency.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// V2's landing search, one question at a time. See #38 and `step-search.tsx`.
///
/// Every word here comes from the generated ARB. The first version of this file asked "Where
/// are you going?" as a string literal, which was wrong twice over: the parity checklist
/// forbids literal copy, and V2 actually asks "Where do you want to stay?". The strings were
/// missing because `search.steps` was added to V2 *after* the commit this app was pinned to —
/// the pin was bumped and the copy regenerated rather than invented here.
enum StepMode { stays, flights }

/// The field's edge on the Stage: a hairline on the glass at the panel's inner radius, in
/// place of the theme's outline — which is drawn for a field on a page, not on a photograph.
final _fieldEdge = OutlineInputBorder(
  borderRadius: BorderRadius.circular(TwRadius.xl),
  borderSide: const BorderSide(color: Color(0x1FFFFFFF)),
);

const _steps = <StepMode, List<_StepId>>{
  StepMode.stays: [_StepId.where, _StepId.when, _StepId.who],
  StepMode.flights: [
    _StepId.trip,
    _StepId.from,
    _StepId.to,
    _StepId.when,
    _StepId.who,
  ],
};

enum _StepId { trip, where, from, to, when, who }

/// How many rows the list holds.
///
/// Three was chosen so the heading, tabs, question, list and the button under it still fit the
/// screen. Now that properties are offered beside places, three rows stopped being a tidy list
/// and became a filter: "new york" matched three hotels named after the city and New York
/// itself never reached the screen. The panel is bounded and scrolls instead, so what keeps
/// the stage on screen is its height rather than how few things it is allowed to know about.
/// V2 caps it at the same number for the same reason.
const _maxOptions = 8;

/// The tallest the suggestion panel may be, in logical pixels — about five rows.
///
/// A list that grows with its contents pushes the field it belongs to up behind the keyboard,
/// which is the fault `_revealPanel` exists to undo. Bounding it is cheaper than reacting to it.
const _maxListHeight = 272.0;

/// The places offered before anything is typed, as `stages.ts` lists them. The country names
/// sit beside the cities there too — labels on a constant, not translated copy.
const _picks = [
  (
    city: 'Seoul',
    countryCode: 'KR',
    country: 'South Korea',
    image: 'assets/images/destinations/seoul.webp',
  ),
  (
    city: 'Tokyo',
    countryCode: 'JP',
    country: 'Japan',
    image: 'assets/images/destinations/tokyo.webp',
  ),
  (
    city: 'Bali',
    countryCode: 'ID',
    country: 'Indonesia',
    image: 'assets/images/destinations/bali.webp',
  ),
  (
    city: 'Oklahoma City',
    countryCode: 'US',
    country: 'United States',
    image: 'assets/images/destinations/downtown-dusk.webp',
  ),
];

class StepSearch extends StatefulWidget {
  const StepSearch({required this.mode, super.key});

  final StepMode mode;

  @override
  State<StepSearch> createState() => _StepSearchState();
}

class _StepSearchState extends State<StepSearch>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _index = 0;

  DestinationSuggestion? _place;
  DestinationSuggestion? _origin;
  DestinationSuggestion? _destination;
  bool? _roundTrip;
  DateTimeRange? _dates;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  int _adults = 2;
  int _children = 0;

  final _query = TextEditingController();
  final _queryFocus = FocusNode();

  /// The panel holding the field and the places under it, so it can be scrolled into view.
  final _panelKey = GlobalKey();

  List<DestinationSuggestion> _options = const [];
  Timer? _debounce;
  bool _looking = false;
  bool _searched = false;
  String _optionsQuery = '';

  /// Offered on the "where" step while the field is empty. See [_loadQuickPicks].
  List<DestinationSuggestion> _recent = const [];
  List<DestinationSuggestion> _trending = const [];

  /// The promoted "from" price on each tile, by city, where api-v2 has one. See
  /// [_loadTilePrices].
  Map<String, ({num price, String currency})> _tilePrices = const {};

  /// Theirs first, then everyone else's, and nowhere twice.
  ///
  /// Seeded with the tiles below so a chip reading "Seoul" never sits directly above a
  /// photograph of Seoul — two answers to one question, in the same panel.
  List<String> get _quickPicks {
    final seen = <String>{for (final p in _picks) p.city.toLowerCase()};
    final out = <String>[];
    for (final city in [..._recent, ..._trending].map((d) => d.name)) {
      final name = city.trim();
      if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
      out.add(name);
      if (out.length == 6) break;
    }
    return out;
  }

  /// The nudge an unanswered step gives when Next is pressed, as V2's `setShake` does.
  ///
  /// The button used to be disabled instead, which is how #78 was raised: a greyed-out
  /// primary action with nothing saying what it wants reads as a broken button, and a
  /// disabled control cannot tell you why it is disabled. V2 leaves it live and moves the
  /// panel, so the answer arrives where the reader is already looking.
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  /// Which ask is the current one. Incremented by every keystroke and by a pick, so a reply
  /// to an older ask is dropped instead of overwriting a newer state.
  int _ask = 0;

  List<_StepId> get _flow => _steps[widget.mode]!;
  _StepId get _step => _flow[_index];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _queryFocus.addListener(_revealPanel);
    _loadQuickPicks();
    if (widget.mode == StepMode.stays) _loadTilePrices();
  }

  /// V2's tiles carry "from ₩98,000" where a promoted stay is there. Asked once per tile, in
  /// parallel, and each tile keeps its plain caption if its price does not come.
  Future<void> _loadTilePrices() async {
    final found = await Future.wait([
      for (final pick in _picks) featuredStaysApi.fromPrice(pick.city, pick.countryCode),
    ]);
    if (!mounted) return;
    setState(() => _tilePrices = {
      for (var i = 0; i < _picks.length; i++)
        _picks[i].city: ?found[i],
    });
  }

  bool _homeSet = false;

  /// A flight leaves from the traveller's home airport unless they say otherwise, as V2's
  /// `homeAirport(locale)` sets it: Seoul in Korean, Tokyo in Japanese, Manila otherwise.
  /// Set once, on the first build that has a locale, so a later change of mind stands.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_homeSet || widget.mode != StepMode.flights) return;
    _homeSet = true;
    _origin = homeAirportFor(Localizations.localeOf(context).languageCode);
  }

  /// The answer this step already holds, written back into the field on arrival, so a step
  /// returned to (or the origin set from the home airport) reads as answered.
  void _showAnswer() {
    final answer = switch (_step) {
      _StepId.where => _place,
      _StepId.from => _origin,
      _StepId.to => _destination,
      _ => null,
    };
    _query.text = answer?.name ?? '';
  }

  /// What the list under the field shows: what was typed for, or, on an empty airport field,
  /// V2's popular airports, without whichever one the other end of the flight already is.
  List<DestinationSuggestion> get _listed {
    if (_options.isNotEmpty) return _options;
    if ((_step == _StepId.from || _step == _StepId.to) && _query.text.trim().isEmpty) {
      final other = _step == _StepId.from ? _destination?.iata : _origin?.iata;
      return [
        for (final a in kPopularAirports)
          if (a.iata != other) a,
      ].take(_maxOptions).toList();
    }
    return const [];
  }

  /// What to offer before anything is typed.
  ///
  /// Both are best-effort and neither blocks the field: the photograph tiles are already
  /// there, so a trending call that fails or a device with nothing remembered simply shows
  /// what it always showed. Fetched once on arrival rather than per keystroke — this is the
  /// answer to "I don't know where yet", and it does not change while somebody decides.
  Future<void> _loadQuickPicks() async {
    final remembered = await recentDestinations.readPlaces();
    if (mounted && remembered.isNotEmpty) setState(() => _recent = remembered);

    final popular = await destinationsApi.trending();
    if (mounted && popular.isNotEmpty) {
      setState(() => _trending = popular);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _queryFocus.removeListener(_revealPanel);
    _debounce?.cancel();
    _query.dispose();
    _queryFocus.dispose();
    _shake.dispose();
    super.dispose();
  }

  /// The keyboard arrived, left, or changed size.
  ///
  /// This is the signal, not the focus change: focus fires while the keyboard is still on its
  /// way up, so a scroll computed there is measured against a viewport that is about to
  /// shrink by half. `didChangeMetrics` fires again once the inset is real.
  @override
  void didChangeMetrics() => _revealPanel();

  /// Puts the field at the top of what is left of the screen.
  ///
  /// The places a traveller is choosing between are drawn inside the same panel as the field,
  /// below it — so with the keyboard up and the panel where the page happens to have left it,
  /// the suggestions are behind the keyboard and typing "Manila" appears to do nothing. There
  /// is no scrollbar hint either; the screen simply looks like it has stopped working.
  ///
  /// Aligned to the very top rather than merely nudged into view: at three suggestions the
  /// panel is short, and the room above the keyboard is the scarce thing. The question and the
  /// step dots scroll away, which is the right trade while someone is mid-answer.
  void _revealPanel() {
    if (!_queryFocus.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _panelKey.currentContext;
      if (!mounted || ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    });
  }

  /// Typing does not ask on every keystroke: the destinations endpoint reaches a supplier.
  ///
  /// Each lookup carries the number of the ask that started it, and only the newest may
  /// land. Without that, the request in flight when a suggestion is tapped comes back
  /// afterwards and writes its own answer over the choice — which is how a picked Manila
  /// ended up captioned "No places match Manila".
  void _onTyped(String value, {required bool airports}) {
    _debounce?.cancel();
    final ask = ++_ask;

    // The answer belongs to the text that produced it. Changing the text — editing it,
    // clearing it, typing somewhere else entirely — makes the place that was chosen no
    // longer the place being asked about, so it is dropped here rather than left behind.
    //
    // It used to survive: clear the field after choosing Seoul and `_place` was still
    // Seoul, so Next advanced and the search ran on a destination the traveller had
    // visibly removed. See #84. Setting the field from `_pick` does not come through
    // here — a controller assignment does not call `onChanged` — so choosing a place
    // cannot clear the choice it has just made.
    _clearAnswer();

    _debounce = Timer(const Duration(milliseconds: 250), () async {
      if (!mounted || ask != _ask) return;
      setState(() => _looking = true);
      final found = await destinationsApi.search(value, forFlights: airports);
      if (!mounted || ask != _ask) return;
      setState(() {
        // `null` is "we could not find out" — a dropped request, not an answer. The places
        // already listed stand, because emptying the panel on one lost connection turns a
        // flaky signal into a field that looks broken. `_searched` is left alone with them,
        // so "no places match" is never shown over a list that still has places in it.
        if (found != null) {
          _optionsQuery = value.trim();
          _options = found.take(_maxOptions).toList();
          _searched = value.trim().length >= 2;
        }
        _looking = false;
      });
      // The panel just grew by up to three rows. Those rows are the answer to what was typed,
      // so they are the part that has to be above the keyboard, not merely the field.
      _revealPanel();
    });
  }

  /// Forgets whichever place this step holds, and redraws so Next follows it.
  void _clearAnswer() {
    setState(() {
      switch (_step) {
        case _StepId.where:
          _place = null;
        case _StepId.from:
          _origin = null;
        case _StepId.to:
          _destination = null;
        default:
          break;
      }
    });
  }

  /// The three steps that are answered by naming a place, and so carry a search field.
  ///
  /// They are the steps where "is the field empty" is a question with a meaning: the others
  /// are answered by tapping a card, a day or a counter, and have no text to be empty.
  bool get _isPlaceStep =>
      _step == _StepId.where || _step == _StepId.from || _step == _StepId.to;

  /// Whether Next may be pressed at all, which is not the same as whether it will advance.
  ///
  /// An empty field means nothing has been asked for yet, so the action is dead (#85). Typed
  /// text that matches nothing chosen is a different state: the action is live and says what
  /// it still wants, because a traveller who has typed has asked a question and deserves an
  /// answer rather than a control that has gone quiet on them (#78).
  bool get _offered => !_isPlaceStep || _query.text.trim().isNotEmpty;

  bool get _answered => switch (_step) {
    _StepId.trip => _roundTrip != null,
    _StepId.where => _place != null,
    _StepId.from => _origin != null,
    _StepId.to => _destination != null,
    // V2 says so outright: optional, and it will pick dates for you.
    _StepId.when => true,
    _StepId.who => true,
  };

  Future<void> _next() async {
    final q = _query.text.trim();
    if (_step == _StepId.where && _place == null && q.length >= 2) {
      final ask = _ask;
      final rows = _optionsQuery == q ? _options : await destinationsApi.search(q);
      if (!mounted || ask != _ask || _step != _StepId.where) return;
      String normalize(String text) => text.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
      final matches = rows?.where((row) => normalize(row.name) == normalize(q));
      if (matches?.length == 1 && matches!.single.isHotel) _pick(matches.single);
    }
    // Pressed before the step has an answer: say so and put the cursor where the answer
    // goes, rather than sitting there greyed out. V2's `next()` does exactly this.
    if (!_answered) {
      _shake.forward(from: 0);
      if (_step == _StepId.where ||
          _step == _StepId.from ||
          _step == _StepId.to) {
        _queryFocus.requestFocus();
      }
      return;
    }
    if (_index < _flow.length - 1) {
      setState(() {
        _index++;
        _showAnswer();
        _options = const [];
        _optionsQuery = '';
        _searched = false;
      });
      return;
    }
    _finish();
  }

  void _finish() {
    final store = tripSearchStore;
    if (_dates != null) store.setDates(_dates!.start, _dates!.end);
    store.setAdults(_adults);

    if (widget.mode == StepMode.stays) {
      store.setChildren(_children);
      final place = _place!;
      if (place.isHotel) {
        context.go(Uri(path: '/hotels', queryParameters: {
          'hotelId': place.id, 'destination': place.name,
        }).toString());
      } else {
        store.setDestination(place);
        context.go('/hotels');
      }
    } else {
      if (_origin?.iata != null) store.setOrigin(_origin!.iata!);
      if (_destination?.iata != null) store.setAirport(_destination!.iata!);
      context.go('/flights');
    }
  }

  /// The line under the button: what has been chosen, or that this step can be skipped.
  String? _note(AppLocalizations t) {
    if (_step == _StepId.when) return t.search_steps_datesOptional;
    final chosen = switch (_step) {
      _StepId.where => _place,
      _StepId.from => _origin,
      _StepId.to => _destination,
      _ => null,
    };
    return chosen == null ? null : t.search_steps_selected(chosen.name);
  }

  /// Tapping a day either starts a stay or moves the day it ends.
  ///
  /// The first tap sets both ends, so a single night is a single tap. Every later tap after
  /// that day moves the check-out to it — further out to stay longer, back towards the start
  /// to stay less — and a tap on or before the start begins again from there. A traveller
  /// picking dates rarely means "clear what I chose", so nothing here clears.
  ///
  /// It used to stop once both ends were set: with a range already chosen, the next tap threw
  /// it away and started over. Two taps is how most stays are picked, so the third tap landed
  /// on anyone correcting themselves — and because the obvious correction is one day further
  /// out, it read as a cap. See #76, reported as "limited to 2 days".
  ///
  /// V2's `selectDay` still restarts on that third tap. This is a deliberate divergence from
  /// the Design Source rather than an oversight: the same report belongs on the web.
  /// Null when the tap cleared the stay rather than changed it.
  DateTimeRange? _extendRange(DateTime day) {
    final current = _dates;

    // Tapping the day the stay starts on takes it back off, whether that day is the whole
    // selection or one end of a range. Dates are optional here — the note under the step
    // says so, and skipping them has the app choose — so having chosen a day and changed
    // your mind, there has to be a way back to none. There was not: every tap replaced the
    // selection with another one and the only escape was to leave the step. See #83.
    if (current != null && day == DateUtils.dateOnly(current.start)) return null;

    if (widget.mode == StepMode.flights && _roundTrip == false) {
      return DateTimeRange(start: day, end: day);
    }
    if (current == null || !day.isAfter(current.start)) {
      return DateTimeRange(start: day, end: day);
    }
    return DateTimeRange(start: current.start, end: day);
  }

  /// Choose a place by name alone, as the tiles and the chips both do.
  ///
  /// Set outright, never looked up. Searching for it instead made a promoted place depend on
  /// the destinations endpoint answering a second time, and when it did not, the tile just
  /// tapped came back as "No places match Seoul".
  void _pickCity(String city) => _pick(
        [..._recent, ..._trending].where((d) => d.name == city).firstOrNull ?? DestinationSuggestion(
          id: city,
          kind: DestinationKind.city,
          name: city,
        ),
      );

  void _pick(DestinationSuggestion option) {
    // The question is answered, so nothing may still be asking it: the timer is dropped
    // and the counter moved on, which makes any reply already on its way stale.
    _debounce?.cancel();
    _ask++;

    // Only a stay, and only a place: an airport is picked on the way to somewhere, and a
    // property is not a destination to offer back as a chip that would search for its name.
    if (_step == _StepId.where && (option.kind == DestinationKind.city || option.kind == DestinationKind.country)) {
      // Not awaited — writing it down must not sit between the tap and the next step.
      recentDestinations.rememberPlace(option).then((saved) {
        if (mounted) setState(() => _recent = saved);
      });
    }

    setState(() {
      switch (_step) {
        case _StepId.where:
          _place = option;
        case _StepId.from:
          _origin = option;
        default:
          _destination = option;
      }
      _query.text = option.name;
      _options = const [];
      _optionsQuery = '';
      _searched = false;
      _looking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    // Always on the showcase photograph, whatever the app theme: V2 docks this panel on
    // the stage, not on the page, so its chrome is light-on-dark either way.
    const dark = true;

    return AnimatedBuilder(
      animation: _shake,
      // Built once, not per frame: the shake moves the panel, it does not rebuild it.
      child: _panel(context, t, dark),
      builder: (context, panel) => Transform.translate(
        // Three passes left and right that die away, so the panel settles rather than
        // stopping dead. Still at rest, where `_shake.value` is 0.
        offset: Offset(
          math.sin(_shake.value * math.pi * 6) * 10 * (1 - _shake.value),
          0,
        ),
        child: panel,
      ),
    );
  }

  Widget _panel(BuildContext context, AppLocalizations t, bool dark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepTrail(flow: _flow, index: _index, t: t, dark: dark),
        SizedBox(height: TwSpace.of(4)),
        Text(
          _question(t),
          style: TextStyle(
            fontFamily: TwFonts.display,
            fontSize: TwText.xl.size,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        SizedBox(height: TwSpace.of(3)),
        _body(context, t, dark),
        // Nothing to leave room for on the first place step, where Back has no step to go
        // back to and Next now sits in the field.
        if (_index > 0 || !_isPlaceStep) SizedBox(height: TwSpace.of(4)),
        // Wrap, not Row: V2 sets `flexWrap: wrap` on this pair, and it is needed —
        // "Back" beside "Next: travellers" is four pixels too wide for a phone, and a
        // Row answers that with the striped overflow bar rather than a second line.
        Wrap(
          // Centred with the trail and the heading above it. Back and Next stay a
          // pair; it is the pair that sits in the middle.
          alignment: WrapAlignment.center,
          spacing: TwSpace.of(3),
          runSpacing: TwSpace.of(3),
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_index > 0)
              GlassPill(
                label: t.search_steps_back,
                icon: Icons.arrow_back_rounded,
                onPressed: () => setState(() {
                  _index--;
                  _showAnswer();
                  _options = const [];
                  _optionsQuery = '';
                  _searched = false;
                }),
              ),
            // On a place step this action lives at the end of the search field instead,
            // beside the thing it acts on (#85). Back stays here either way: it undoes the
            // step rather than submitting it, so it does not belong in the field.
            if (!_isPlaceStep)
              GradientPill(
                label: _nextLabel(t),
                icon: _index == _flow.length - 1 ? Icons.search_rounded : null,
                trailingIcon: _index == _flow.length - 1
                    ? null
                    : Icons.arrow_forward_rounded,
                // Never disabled. See `_shake`: an unanswered step is told, not greyed out.
                onPressed: _next,
              ),
          ],
        ),
        if (_note(t) case final note?) ...[
          SizedBox(height: TwSpace.of(2)),
          StageNote(note),
        ],
      ],
    );
  }

  String _question(AppLocalizations t) => switch (_step) {
    _StepId.trip => t.search_steps_askTrip,
    _StepId.where => t.search_steps_askStay,
    _StepId.from => t.search_steps_askFrom,
    _StepId.to => t.search_steps_askTo,
    // A flight is not a stay. This asked "언제 묵으세요?" — when are you staying — on the
    // date step of a flight search, because both modes took the stay question. V2 picks
    // between them on mode and `search_whenFlying` was already translated here, unused.
    _StepId.when => widget.mode == StepMode.flights
        ? t.search_whenFlying
        : t.search_steps_askStayDates,
    _StepId.who => t.search_steps_who,
  };

  /// V2 names the step you are going to, not the one you are on — "Next: dates".
  String _nextLabel(AppLocalizations t) {
    if (_index == _flow.length - 1) {
      return widget.mode == StepMode.stays
          ? t.search_steps_searchStays
          : t.search_steps_searchFlights;
    }
    return switch (_flow[_index + 1]) {
      _StepId.when => t.search_steps_nextDates,
      _StepId.from => t.search_steps_nextOrigin,
      _StepId.to => t.search_steps_nextDestination,
      _ =>
        widget.mode == StepMode.flights
            ? t.search_steps_nextTravellers
            : t.search_steps_nextGuests,
    };
  }

  Widget _body(BuildContext context, AppLocalizations t, bool dark) {
    switch (_step) {
      // Two cards side by side, each with its icon, title and the line under it — the
      // arrow for a one-way, the swap for a return.
      case _StepId.trip:
        // Both cards stand as tall as the taller one, so the pair reads as a pair
        // however the notes wrap. `stretch` alone cannot do that here: this Row sits
        // in a scrolling Column, where its height is unbounded, and stretching into
        // an unbounded height throws during layout — which on a device is not an
        // error message but a frozen, half-painted screen. IntrinsicHeight measures
        // the taller card first and gives the Row a real height to stretch into.
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (round, icon, title, note) in [
                (
                  false,
                  Icons.arrow_forward_rounded,
                  t.search_oneWay,
                  t.search_steps_oneWayNote,
                ),
                (
                  true,
                  Icons.swap_horiz_rounded,
                  t.search_roundTrip,
                  t.search_steps_roundTripNote,
                ),
              ])
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: round ? 0 : TwSpace.of(3)),
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _roundTrip = round;
                        if (!round && _dates != null) {
                          _dates = DateTimeRange(
                            start: _dates!.start,
                            end: _dates!.start,
                          );
                        }
                      }),
                      child: GlassPanel(
                        highlighted: _roundTrip == round,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0x1FFFFFFF),
                                borderRadius: BorderRadius.circular(
                                  TwRadius.lg,
                                ),
                              ),
                              child: Icon(icon, size: 16, color: Colors.white),
                            ),
                            SizedBox(height: TwSpace.of(3)),
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: TwText.base.size,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: TwSpace.of(1)),
                            Text(
                              note,
                              style: TextStyle(
                                fontSize: TwText.xs.size,
                                height: 1.4,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );

      // One glass card holding the field and the places under it, rather than a field
      // on the photograph with a list floating beneath it.
      case _StepId.where:
      case _StepId.from:
      case _StepId.to:
        final airports = _step != _StepId.where;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassPanel(
              key: _panelKey,
              padding: EdgeInsets.all(TwSpace.of(3)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _query,
                    focusNode: _queryFocus,
                    autocorrect: false,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: airports
                          ? t.search_cityAirportPlaceholder
                          : t.search_steps_placePlaceholder,
                      hintStyle: const TextStyle(color: Colors.white54),
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      prefixIconColor: Colors.white70,
                      // The step's own action, at the end of the thing it acts on (#85).
                      // Dead while there is nothing typed, because an empty field is a
                      // question nobody has asked yet.
                      suffixIcon: _FieldAction(
                        tooltip: _nextLabel(t),
                        enabled: _offered,
                        last: _index == _flow.length - 1,
                        onPressed: _next,
                      ),
                      suffixIconConstraints: const BoxConstraints(
                        minWidth: 56,
                        minHeight: 40,
                      ),
                      // The app theme fills every input with the page
                      // surface, which on the Stage is white over the
                      // photograph — the field read as a solid white
                      // block. The Stage takes none of the theme, so it
                      // states its own fill and edge here.
                      filled: true,
                      fillColor: const Color(0x14FFFFFF),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: TwSpace.of(3),
                        vertical: TwSpace.of(3),
                      ),
                      border: _fieldEdge,
                      enabledBorder: _fieldEdge,
                      focusedBorder: _fieldEdge,
                    ),
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _next(),
                    onChanged: (v) => _onTyped(v, airports: airports),
                  ),
                  if (_listed.isNotEmpty)
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxHeight: _maxListHeight,
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: _listed.length,
                        itemBuilder: (_, i) => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Divider(
                              color: Colors.white.withValues(alpha: 0.08),
                              height: 1,
                            ),
                            PlaceRow(
                              option: _listed[i],
                              onTap: () => _pick(_listed[i]),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_looking)
                    Padding(
                      padding: EdgeInsets.only(top: TwSpace.of(3)),
                      child: const Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                  if (_searched && _options.isEmpty && !_looking)
                    Padding(
                      padding: EdgeInsets.only(top: TwSpace.of(3)),
                      child: StageNote(
                        t.search_steps_noPlaceMatch(_query.text),
                      ),
                    ),
                ],
              ),
            ),
            // Where this person was looking, and where everyone else is going. Chips rather
            // than a second grid: the stage has to keep the question, the field and the
            // button on one screen with the keyboard up, which is the same reason the
            // suggestion list is capped and bounded.
            if (_step == _StepId.where &&
                _options.isEmpty &&
                _query.text.isEmpty &&
                _quickPicks.isNotEmpty) ...[
              SizedBox(height: TwSpace.of(4)),
              Wrap(
                spacing: TwSpace.of(2),
                runSpacing: TwSpace.of(2),
                children: [
                  for (final city in _quickPicks)
                    // The Stage's own pill, not Material's chip: a chip paints the app's
                    // `canvasColor` under whatever colour it is given, and on the photograph
                    // that is the white page background — the row came out as blank white
                    // pills with white text on them.
                    GlassPill(
                      dense: true,
                      label: city,
                      icon: _recent.any((r) => r.name.toLowerCase() == city.toLowerCase())
                          ? Icons.history
                          : Icons.trending_up,
                      // Set outright, never looked up — the same reasoning as the tiles
                      // below: a place offered here must not depend on the destinations
                      // endpoint answering a second time to be choosable.
                      onPressed: () => _pickCity(city),
                    ),
                ],
              ),
            ],
            // Before anything is typed, the places we promote — as V2 offers them.
            if (_step == _StepId.where &&
                _options.isEmpty &&
                _query.text.isEmpty) ...[
              SizedBox(height: TwSpace.of(4)),
              Text(
                t.search_steps_orPickOne.toUpperCase(),
                style: TextStyle(
                  fontSize: TwText.xs.size,
                  fontWeight: FontWeight.w600,
                  letterSpacing: TwText.xs.size * 0.1,
                  color: Colors.white60,
                ),
              ),
              SizedBox(height: TwSpace.of(2)),
              // V2's `pickTile` sets the destination outright and marks the field
              // as untyped — see `_pickCity`, which the chips above share.
              _PickGrid(onPick: _pickCity, prices: _tilePrices),
            ],
          ],
        );

      // A month at a time, in a card: V2 shows the calendar itself rather than a button
      // that opens one.
      case _StepId.when:
        return GlassPanel(
          padding: EdgeInsets.all(TwSpace.of(3)),
          child: MonthCalendar(
            month: _month,
            range: _dates,
            onMonth: (m) => setState(() => _month = m),
            onPick: (d) => setState(() => _dates = _extendRange(d)),
          ),
        );

      case _StepId.who:
        return GlassPanel(
          padding: EdgeInsets.symmetric(
            horizontal: TwSpace.of(4),
            vertical: TwSpace.of(2),
          ),
          child: Column(
            children: [
              Counter(
                label: t.landing_search_adults,
                sublabel: '18+',
                value: _adults,
                fewerLabel: t.search_steps_fewerAdults,
                moreLabel: t.search_steps_moreAdults,
                onChanged: (v) => setState(() => _adults = v.clamp(1, 8)),
              ),
              Divider(color: Colors.white.withValues(alpha: 0.08), height: 1),
              Counter(
                label: t.landing_search_children,
                sublabel: '0–17',
                value: _children,
                fewerLabel: t.search_steps_fewerChildren,
                moreLabel: t.search_steps_moreChildren,
                onChanged: (v) => setState(() => _children = v.clamp(0, 9)),
              ),
            ],
          ),
        );
    }
  }
}

/// Where you are in the questions: ① Where — ② When — ③ Who.
class _StepTrail extends StatelessWidget {
  const _StepTrail({
    required this.flow,
    required this.index,
    required this.t,
    required this.dark,
  });

  final List<_StepId> flow;
  final int index;
  final AppLocalizations t;
  final bool dark;

  String _label(_StepId id) => switch (id) {
    _StepId.trip => t.search_steps_trip,
    _StepId.where => t.search_steps_where,
    _StepId.from => t.search_steps_from,
    _StepId.to => t.search_steps_to,
    _StepId.when => t.search_steps_when,
    _StepId.who => t.search_steps_who,
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: t.search_steps_navLabel,
      child: Row(
        // Centred with the stage heading above it. The trail still hugs its own
        // steps rather than stretching; it is the group that is centred.
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < flow.length; i++) ...[
            if (i > 0)
              Container(
                // V2: `width: clamp(12px, 4vw, 40px)`, and it does not stretch — the trail
                // hugs its steps rather than spanning the screen.
                width: (MediaQuery.sizeOf(context).width * 0.04).clamp(
                  12.0,
                  40.0,
                ),
                height: 1,
                margin: EdgeInsets.symmetric(horizontal: TwSpace.of(2.5)),
                color: dark ? const Color(0x33FFFFFF) : TwPalette.slate200,
              ),
            _TrailStep(
              number: i + 1,
              label: _label(flow[i]),
              current: i == index,
              done: i < index,
              dark: dark,
              // V2 hides every label but the one being answered below 420px: five named
              // steps do not fit a phone, and the row overflowed — which Flutter draws as
              // the striped bar and reports as a layout error on every frame.
              named: i == index || MediaQuery.sizeOf(context).width > 420,
            ),
          ],
        ],
      ),
    );
  }
}

class _TrailStep extends StatelessWidget {
  const _TrailStep({
    required this.number,
    required this.label,
    required this.current,
    required this.done,
    required this.dark,
    required this.named,
  });

  final int number;
  final String label;
  final bool current;

  /// Whether the step's name is drawn beside its number. False for the steps a phone leaves
  /// as numbers alone — see the trail above.
  final bool named;

  /// Answered already: the reference ticks these rather than leaving the number.
  final bool done;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final dim = dark ? TwPalette.slate400 : TwPalette.slate500;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: current || done ? TwPalette.blue600 : Colors.transparent,
            border: current || done ? null : Border.all(color: dim),
          ),
          child: Text(
            '$number',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: current ? Colors.white : dim,
            ),
          ),
        ),
        if (named) ...[
          SizedBox(width: TwSpace.of(1.5)),
          Text(
            label,
            style: TextStyle(
              fontSize: TwText.sm.size,
              fontWeight: current ? FontWeight.w700 : FontWeight.w500,
              color: current ? (dark ? Colors.white : TwPalette.slate900) : dim,
            ),
          ),
        ],
      ],
    );
  }
}

/// The four promoted places, two up.
String _fromPrice(({num price, String currency}) p) {
  final shown = exchangeRates.convertForDisplay(p.price, p.currency, brandCurrency);
  return formatMoney(shown.amount, shown.currency);
}

class _PickGrid extends StatelessWidget {
  const _PickGrid({required this.onPick, this.prices = const {}});

  final ValueChanged<String> onPick;

  /// Promoted prices by city. Shown in the brand's currency where the rates are live, and in
  /// the price's own otherwise, as every other converted price in the app is.
  final Map<String, ({num price, String currency})> prices;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: TwSpace.of(2),
      crossAxisSpacing: TwSpace.of(2),
      childAspectRatio: 1.6,
      children: [
        for (final pick in _picks)
          InkWell(
            onTap: () => onPick(pick.city),
            borderRadius: BorderRadius.circular(TwRadius.xl),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(TwRadius.xl),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(pick.image, fit: BoxFit.cover),
                  // The photograph alone leaves the names unreadable over a
                  // bright sky, so they sit on a wash from the foot up.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Color(0xCC000000), Color(0x00000000)],
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(TwSpace.of(2)),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pick.city,
                          style: TextStyle(
                            fontSize: TwText.sm.size,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          pick.country,
                          style: TextStyle(
                            fontSize: TwText.xs.size,
                            color: Colors.white70,
                          ),
                        ),
                        if (prices[pick.city] case final p?)
                          Text(
                            AppLocalizations.of(context)!.landing_journey_strip_from(_fromPrice(p)),
                            style: TextStyle(
                              fontSize: TwText.xs.size,
                              color: Colors.white70,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The step's action, drawn at the end of the search field rather than under the panel.
///
/// V2 keeps Back and Next together below the card, and that is what this was. QA asked for
/// the forward action to sit with the field it submits (#85), which puts the one thing to
/// press where the answer is being typed. Back stays below: it leaves the step rather than
/// completing it, and does not belong inside the question.
///
/// Disabled is a real state here, unlike on the pill it replaces. An empty field is a
/// question nobody has asked yet, so there is nothing to carry forward and the control says
/// so by going quiet. Once there is text it is live even when nothing has been chosen from
/// the list — pressing it then is answered by the panel's nudge, not by silence (#78).
class _FieldAction extends StatelessWidget {
  const _FieldAction({
    required this.tooltip,
    required this.enabled,
    required this.last,
    required this.onPressed,
  });

  final String tooltip;
  final bool enabled;

  /// The final step searches rather than advancing, and carries the magnifier for it.
  final bool last;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        child: Tooltip(
          message: tooltip,
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(
                gradient: enabled ? brandGradient : null,
                color: enabled ? null : const Color(0x1FFFFFFF),
                shape: BoxShape.circle,
              ),
              child: InkWell(
                onTap: enabled ? onPressed : null,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(
                    child: Icon(
                      last ? Icons.search_rounded : Icons.arrow_forward_rounded,
                      size: 18,
                      color: enabled ? Colors.white : Colors.white38,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
