import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' hide Size;
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb show Position;

import 'package:cheapest_go_mobile/features/hotels/components/stay_card_layer.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_card_painter.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_map_card.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_pin_painter.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_pins.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/catalog/travel_catalog.dart';
import 'package:cheapest_go_mobile/shared/lib/hotel_image.dart';
import 'package:cheapest_go_mobile/shared/utils/currency.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// The search results as a map, as V2 draws them. See #39.
///
/// The markers are the map's own annotations, painted to images by [StayPinPainter] and handed
/// to Mapbox against a coordinate. The map then moves them: a pan carries the pins with the
/// streets, frame for frame, because nothing in Dart is deciding where they go.
///
/// What this replaced: the same pins as Flutter widgets positioned over the map from
/// `pixelsForCoordinates`. Every camera change had to ask the map where each coordinate had
/// landed and then lay the pins out again — two hops and a frame behind — so during a drag the
/// pins visibly slid across the map and settled afterwards.
///
/// Which stays are drawn as one is still decided here, and only when the camera stops: pins
/// that would overlap are collected into a cluster, so zooming parts them with no zoom-level
/// thresholds to keep in step.
class StayMap extends StatefulWidget {
    const StayMap({
        required this.hotels,
        required this.currency,
        required this.onSelect,
        required this.onOpen,
        this.selectedId,
        this.card,
        this.onMapTap,
        this.topInset = 0,
        super.key,
    });

    final List<Hotel> hotels;
    final String currency;

    /// A pin was pressed: one stay, or the cheapest of a cluster.
    final ValueChanged<Hotel> onSelect;

    /// The **Stay Card** was pressed, or the pin of the stay already showing. Open the stay.
    final ValueChanged<Hotel> onOpen;

    final String? selectedId;

    /// The card's own state — its gallery, and the photograph ready to be painted. The map
    /// draws the card itself (ADR-0008), so it needs the thing to draw, not a widget.
    final StayCardModel? card;

    /// The map was pressed, away from any pin and away from the card. The selected stay is
    /// dismissed on this, as is the card's own close control; a second press on the stay's own
    /// pin opens the property instead of closing the card (client decision, 2026-11-23).
    final VoidCallback? onMapTap;

    /// How much of the map's top edge is covered by the screen's search bar. The camera eases
    /// a newly selected card clear of it, since a **Map-Locked** card cannot be nudged out of
    /// the way afterwards without the drift that being map-locked exists to remove.
    final double topInset;

    @override
    State<StayMap> createState() => _StayMapState();
}

/// How close two pins may come before they are drawn as one, in logical pixels. V2's
/// `CLUSTER_RADIUS`, which its own note calls a marker-count dial rather than a distance.
const double _clusterRadius = 80;

/// V2's `CLUSTER_MAX_ZOOM`: past this, every stay stands on its own however close they are.
const double _clusterMaxZoom = 16;

/// Where the stand-in map puts one coordinate along one axis.
///
/// A plain linear fit of the bounds into the box with a 60px inset, which is enough for a
/// test to tell one pin from another and to find the card over the right one. Top level so
/// the stand-in map and the anchor it reports are provably the same projection.
double _headlessPlace(double v, double min, double max, double extent) =>
    max == min ? extent / 2 : 60 + (v - min) / (max - min) * (extent - 160);

/// Mapbox's tiles are 512 wide, so this is the ground resolution at the equator for zoom 0.
const double _metresPerPixelAtZoom0 = 78271.516;

/// Metres to a logical pixel at a given zoom and latitude.
double metresPerPixel(num zoom, double latitude) =>
    _metresPerPixelAtZoom0 * math.cos(latitude * math.pi / 180).abs() / math.pow(2, zoom);

/// How far apart two pins must be, on the ground, to be drawn separately at this zoom.
///
/// Zero past [_clusterMaxZoom], as V2 has it: at that scale two pins a few metres apart are
/// two buildings, and drawing them as one hides the choice between them.
double clusterRadiusMetres({required double zoom, required double latitude}) =>
    zoom >= _clusterMaxZoom ? 0 : metresPerPixel(zoom, latitude) * _clusterRadius;

/// True when every stay in a group sits on one coordinate, so that no zoom can ever part
/// them and the map should open the cheapest instead of flying in forever.
///
/// Asked of **all** of them, which is the whole point. The earlier version asked whether the
/// *closest pair* was zero metres apart, which is a different question with a much commoner
/// answer: among the 96 stays Seoul returns, one duplicated coordinate is ordinary — the live
/// API has three stays on 37.55631,126.92809 — and a single duplicate anywhere in the group
/// made the entire pin refuse to open, leaving the other 93 unreachable from the map.
bool allAtOnePoint(List<Hotel> hotels) {
    final first = hotels.first;
    return hotels.every((h) => h.latitude == first.latitude && h.longitude == first.longitude);
}

/// The zoom to open a cluster at: enough to show the group it stands for, and never less
/// than a step past where the camera already is.
///
/// Framing the group rather than computing the zoom that parts its two closest members. That
/// arithmetic answered the wrong question twice over — it keyed on one pair, so two stays a
/// few metres apart sent the camera to the maximum zoom whatever the other ninety were doing,
/// and at that zoom the rest of the group is off screen. Tapping a pin would leave an empty
/// street. Fitting the bounds cannot do that: what the pin stood for is what fills the frame.
///
/// A cluster covering a city still opens into several pins rather than straight into single
/// stays, which is what supercluster's `getClusterExpansionZoom` does too — one level at a
/// time, tapped again to go deeper.
///
/// The `from + 1` floor is what guarantees a tap always does something. Without it a group
/// wider than the viewport fits at a zoom lower than the current one, the camera pulls back
/// instead of in, and the pin never comes apart however often it is pressed.
///
/// Top level so the tap handler can work it out *before* moving the camera: the pins for the
/// new zoom are painted while the camera is still flying there, and nothing can read a zoom
/// off a camera that has not arrived yet.
double expansionZoomFor({required List<Hotel> hotels, required double from}) {
    final lats = [for (final h in hotels) h.latitude!]..sort();
    final lngs = [for (final h in hotels) h.longitude!]..sort();
    final span = math.max(lats.last - lats.first, lngs.last - lngs.first);

    // Same fit as `_frameHotels`, so opening a cluster and opening the map agree.
    final fit = span <= 0 ? 13.0 : (math.log(360 / span) / math.ln2);
    return math.max(fit, from + 1).clamp(2, _clusterMaxZoom + 1).toDouble();
}

/// Where a group sits, for the camera to centre on: the middle of its bounds rather than of
/// its members, so the frame holds the outliers too.
({double latitude, double longitude}) boundsCentreOf(List<Hotel> hotels) {
    final lats = [for (final h in hotels) h.latitude!]..sort();
    final lngs = [for (final h in hotels) h.longitude!]..sort();
    return (
        latitude: (lats.first + lats.last) / 2,
        longitude: (lngs.first + lngs.last) / 2,
    );
}

class _StayMapState extends State<StayMap> {
    MapboxMap? _map;
    PointAnnotationManager? _pins;

    /// The **Stay Card**, as the map's own annotation. Its own manager so that replacing the
    /// card as the gallery advances never disturbs the pins.
    StayCardLayer? _cards;

    // Load only singles in view. A pan can expose another pin without changing its cluster.
    final _pendingPhotos = <({_Marker marker, Size size, Future<void> Function() load})>[];
    final _photoCache = <String, Uint8List>{};
    int _photoWorkers = 0;

    /// How many pin photographs are fetched at once.
    ///
    /// A pin's picture is 120x120 and about 6KB, so this is a queue waiting on round trips
    /// rather than on bandwidth. Measured on a Note 10+ against Manila: each photograph took
    /// 70ms warm — 30-58ms of it the fetch — and at three at a time a screen of twelve pins
    /// took four waves to fill, which is the delay as the pictures appear one group after
    /// another. Eight costs no more data and spends the waiting in parallel.
    ///
    /// Not unbounded: each one ends in a decode and a repaint, and every pin on a city map
    /// starting at once would compete with the frame being drawn.
    static const _photoWorkerLimit = 8;
    int _pinGeneration = 0;

    /// The markers as last drawn, with where each one was painted, so a press can be answered
    /// without asking the map anything.
    List<({_Marker marker, Size size})> _hit = const [];

    /// The annotations currently on the map, keyed by what each one *is*: its coordinate and
    /// its picture.
    ///
    /// A redraw used to clear the map and send every pin again. Measured on a Note 10+ against
    /// Manila: 80 pins cost 355ms in `createMulti` and 895KB over the platform channel — and it
    /// cost that even on a redraw where 79 of the 80 were identical to the ones already there,
    /// because nothing compared them. Deleting is nearly free (1-6ms); sending the bitmaps is
    /// the whole of it. So a pin whose key is unchanged is now left alone, and only the
    /// difference is sent.
    Map<String, PointAnnotation> _live = {};

    /// The camera as the map last reported it. Every press is answered against this: the card
    /// and the pins are projected from it, which is the same arithmetic that put them there.
    CameraState? _camera;

    /// Drawn for the headless case only; on a device the map holds the markers.
    List<_Marker> _flat = const [];
    Size _size = Size.zero;
    bool _drawing = false;

    /// Another draw was asked for while one was running, so run once more when it ends. The
    /// last word has to be the current state: a skipped draw used to leave the map holding
    /// the pins of the one before it, or none at all if it had already cleared them.
    bool _again = false;

    /// What the pins on the map stand for. A rebuild hands this widget a freshly built list
    /// every time, so identity says nothing; this says whether anything actually changed.
    String? _drawn;

    /// Painted pins, by what is drawn on them. However far a map of eight stays is zoomed it
    /// shows a dozen distinct pills at most, so this stays small and saves every repaint.
    final _pinCache = <String, ({Uint8List bytes, Size size})>{};

    /// Tests have no Mapbox: no token, no platform view, no camera to ask. The pins are still
    /// drawn, on a plain ground, from a straight projection of the bounds — so a test sees
    /// this screen's own layout rather than a stand-in for it.
    bool get _headless {
        try {
            return !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
        } catch (_) {
            return false;
        }
    }

    List<Hotel> get _placed =>
        widget.hotels.where((h) => h.latitude != null && h.longitude != null).toList();

    @override
    void initState() {
        super.initState();
        // The headless stand-in has no map to tell it when to draw, so it is told once here
        // and then only when the stays change. Scheduling it from build instead looped: the
        // draw set state, the state rebuilt, and the rebuild scheduled another draw.
        if (_headless) WidgetsBinding.instance.addPostFrameCallback((_) => _redraw());
        widget.card?.addListener(_repaintCard);
    }

    @override
    void didUpdateWidget(StayMap old) {
        super.didUpdateWidget(old);
        _redraw();

        // Frame again when the stays themselves change.
        //
        // `_onMapCreated` frames once, and the map is routinely created before the search has
        // answered — so it framed an empty list, returned, and left the camera wherever Mapbox
        // opened. A Manila search was shown over New York: the markers were in the right place,
        // the camera was not. Against a fast local API the stays usually arrived first and the
        // race was invisible, which is why this only showed against dev.
        //
        // Keyed on which stays are placed, not on every rebuild: selecting a pin or redrawing
        // must not yank the camera back from wherever the traveller has panned to.
        if (_mapKeyOf(old.hotels) != _mapKeyOf(widget.hotels) && _placed.isNotEmpty) {
            _frameHotels();
        }

        if (old.card != widget.card) {
            old.card?.removeListener(_repaintCard);
            widget.card?.addListener(_repaintCard);
        }

        // A newly chosen stay gets its card eased into view; the same stay staying chosen does
        // not, or every repaint of the gallery would nudge the camera.
        if (old.selectedId != widget.selectedId) _revealCard();
    }

    /// The placed stays, as one comparable value. Two lists with the same stays in the same
    /// order are the same view, however many times the widget rebuilds around them.
    static String _mapKeyOf(List<Hotel> hotels) => hotels
        .where((h) => h.latitude != null && h.longitude != null)
        .map((h) => h.id)
        .join(',');

    @override
    void dispose() {
        widget.card?.removeListener(_repaintCard);
        _pendingPhotos.clear();
        _pinGeneration++;
        _live = {};
        _pins?.deleteAll();
        _cards?.dispose();
        super.dispose();
    }

    Future<void> _onMapCreated(MapboxMap map) async {
        _cards?.dispose();
        _cards = null;
        _map = map;
        _pins = null;
        _drawn = null;
        _pinGeneration++;
        _live = {};
        _pendingPhotos.clear();
        await map.scaleBar.updateSettings(ScaleBarSettings(enabled: false));
        await map.compass.updateSettings(CompassSettings(enabled: false));
        // Flat and north-up, always. The card over the selected pin is placed by projecting
        // the stay's coordinate here (see `_projectWith`), and that projection is only exact
        // on a map with no bearing and no pitch. Neither gesture does anything for a search
        // map — the pins are flat pills, and a tilted city hides the ones behind it — so they
        // are turned off rather than carried through the arithmetic.
        await map.gestures.updateSettings(
            GesturesSettings(rotateEnabled: false, pitchEnabled: false),
        );
        // The pins' manager is created first so the card's sits above it. The card is one
        // stay's answer and it covers whatever it covers, as V2's popup does over its markers
        // — a neighbour's pin punching through the middle of a photograph reads as a fault.
        // The press order below matches: the card is tested before the pins, so what looks
        // topmost is what answers.
        _pins = await map.annotations.createPointAnnotationManager();
        final cards = await map.annotations.createPointAnnotationManager();
        if (!mounted || _map != map) return;
        _cards = StayCardLayer(map.style, cards);

        // One handler answers every press on this map.
        //
        // Neither manager is given a tap listener of its own. An annotation that has one
        // swallows the press and reports only *which* annotation it was, and the card needs to
        // know *where* on itself it was pressed — the close disc and the gallery arrows are
        // regions of a picture now, not buttons (ADR-0008). With no listener to swallow it,
        // every press arrives here carrying its position, and the hit test below answers it
        // against the same projection that drew the things being pressed.
        map.addInteraction(
            TapInteraction.onMap((context) => _onPress(
                Offset(
                    context.touchPosition.x.toDouble(),
                    context.touchPosition.y.toDouble(),
                ),
            )),
        );

        await _frameHotels();
        await _redraw();
        if (!mounted) return;
        _repaintCard();
        if (widget.selectedId != null) await _revealCard();
    }

    /// Answers a press at [at], in the map's own logical pixels.
    ///
    /// In front-to-back order, which is the order they are drawn in: the card first, because it
    /// stands over the pins; then the pins; then the ground, which dismisses.
    void _onPress(Offset at) {
        final card = widget.card?.hotel;
        if (card != null) {
            final rect = _cardRect(card);
            if (rect != null && rect.contains(at)) {
                switch (StayCardGeometry(photos: widget.card!.photos.length)
                    .hitTest(at - rect.topLeft)) {
                    case StayCardPress.open:
                        widget.onOpen(card);
                    case StayCardPress.close:
                        widget.onMapTap?.call();
                    case StayCardPress.previous:
                        widget.card!.page(-1);
                    case StayCardPress.next:
                        widget.card!.page(1);
                }
                return;
            }
        }

        // The nearest pin whose painted pill holds the press. Nearest rather than first,
        // because pins overlap and the one a traveller means is the one they pressed closest
        // to the middle of.
        _Marker? pressed;
        var closest = double.infinity;
        for (final drawn in _hit) {
            final rect = _pinRect(drawn.marker, drawn.size);
            if (rect == null || !rect.contains(at)) continue;
            final away = (rect.center - at).distanceSquared;
            if (away < closest) {
                closest = away;
                pressed = drawn.marker;
            }
        }

        if (pressed != null) {
            _onMarkerTap(pressed);
            return;
        }
        widget.onMapTap?.call();
    }

    int _galleryStep(Offset at) {
        final card = widget.card;
        final hotel = card?.hotel;
        if (card == null || hotel == null || card.photos.length < 2) return 0;
        final rect = _cardRect(hotel);
        if (rect == null || !rect.contains(at)) return 0;
        return switch (StayCardGeometry(photos: card.photos.length).hitTest(at - rect.topLeft)) {
            StayCardPress.previous => -1,
            StayCardPress.next => 1,
            _ => 0,
        };
    }

    /// Where the card is drawn, in the map's own logical pixels, or null when there is none or
    /// the camera has not been reported yet.
    Rect? _cardRect(Hotel hotel) {
        final camera = _camera;
        if (camera == null || hotel.latitude == null) return null;

        final at = _projectWith(camera, hotel);
        if (at == null) return null;
        return Rect.fromLTWH(
            at.dx - stayMapCardWidth / 2,
            at.dy - stayMapCardPinClearance - stayMapCardHeight,
            stayMapCardWidth,
            stayMapCardHeight,
        );
    }

    /// Where a pin's pill is drawn. Mapbox anchors these at the bottom, so the coordinate is
    /// the middle of the pill's foot.
    Rect? _pinRect(_Marker marker, Size size) {
        final camera = _camera;
        if (camera == null) return null;

        final at = offsetOnMap(
            longitude: marker.longitude,
            latitude: marker.latitude,
            centreLongitude: camera.center.coordinates.lng.toDouble(),
            centreLatitude: camera.center.coordinates.lat.toDouble(),
            zoom: camera.zoom,
            view: _size,
        );
        return Rect.fromLTWH(at.dx - size.width / 2, at.dy - size.height, size.width, size.height);
    }


    /// A pin was pressed.
    ///
    /// One stay selects it. A cluster opens: the camera eases in until the group it stands
    /// for fills the frame, and what was one pin becomes several — tap those and it happens
    /// again until single stays are left, which is how supercluster's
    /// `getClusterExpansionZoom` behaves too.
    ///
    /// A group whose stays are *all* on one coordinate is the exception V2 names: no zoom can
    /// part them, so the cheapest is selected rather than easing in forever. That test is
    /// [allAtOnePoint] and not "are the closest two zero metres apart" — see its note for why
    /// the difference made a 96-stay pin in Seoul impossible to open at all.
    Future<void> _onMarkerTap(_Marker marker) async {
        final map = _map;
        if (marker.hotels.length == 1 || map == null) {
            widget.onSelect(marker.hotels.first);
            return;
        }

        // Only when every stay is on one coordinate is there nothing to open into. Already
        // sorted cheapest first, which is the price the pin was quoting.
        if (allAtOnePoint(marker.hotels)) {
            widget.onSelect(marker.hotels.first);
            return;
        }

        final camera = await map.getCameraState();
        final zoom = expansionZoomFor(hotels: marker.hotels, from: camera.zoom.toDouble());
        final centre = boundsCentreOf(marker.hotels);

        // Painted *while* the camera flies, not after it lands.
        //
        // Leaving the redraw to the idle listener meant the cluster sat whole for the whole
        // flight and a beat beyond it. Awaiting `flyTo` and redrawing after it — which is
        // what this was — is barely better: `flyTo` does not return until the 500 ms
        // animation has finished, so the new pins only began to be encoded once the camera
        // had already stopped, and the pause reads as a tap that did not land.
        //
        // The destination zoom is passed in because `getCameraState` mid-flight answers
        // where the camera is now, not where it is going, and clustering for the wrong zoom
        // would draw the pins that are being flown away from. Annotations are anchored to
        // coordinates, so creating them in the air puts them in the right place, and a press
        // is tested against the live camera rather than against wherever they were drawn.
        final painting = _redraw(atZoom: zoom, atLatitude: centre.latitude, atLongitude: centre.longitude);

        await map.flyTo(
            CameraOptions(
                center: Point(coordinates: mb.Position(centre.longitude, centre.latitude)),
                zoom: zoom,
            ),
            MapAnimationOptions(duration: 500),
        );

        await painting;
    }


    /// Opens on the stays, not on wherever the camera happens to start.
    Future<void> _frameHotels() async {
        final placed = _placed;
        final map = _map;
        if (map == null || placed.isEmpty) return;

        final lats = placed.map((h) => h.latitude!).toList()..sort();
        final lngs = placed.map((h) => h.longitude!).toList()..sort();
        final span = math.max(lats.last - lats.first, lngs.last - lngs.first);

        await map.setCamera(CameraOptions(
            center: Point(coordinates: mb.Position(
                (lngs.first + lngs.last) / 2,
                (lats.first + lats.last) / 2,
            )),
            // One stay has no span to fit, so it gets a street-level zoom rather than infinity.
            zoom: span <= 0 ? 13 : (math.log(360 / span) / math.ln2).clamp(2, 15),
        ));
    }

    /// Regroups and repaints the markers. Called when the camera settles, not while it moves:
    /// the annotations already track the map, so the only thing a camera change alters is
    /// which stays are close enough to be drawn as one.
    /// [atZoom] and [atLatitude] say which camera to cluster for, when the real one is not
    /// there yet — an expanding cluster is painted for the zoom it is flying to. Omitted,
    /// the map's own camera answers, which is every other caller.
    Future<void> _redraw({double? atZoom, double? atLatitude, double? atLongitude}) async {
        final map = _map;
        final pins = _pins;
        final placed = _placed;

        if (_headless || map == null || pins == null) {
            final next = _clusterFlat(placed);
            if (mounted && next.length != _flat.length) setState(() => _flat = next);
            return;
        }
        // One pass at a time: the camera can settle again while the images are still being
        // painted, and two passes would both delete and both create. The second is
        // remembered rather than dropped.
        if (_drawing) {
            _again = true;
            return;
        }
        _drawing = true;

        // Everything this needs from the element tree, taken before the first await: the
        // camera, the images and the annotations are all asynchronous, and a BuildContext is
        // not something to hold across them.
        final t = AppLocalizations.of(context)!;
        final painter = StayPinPainter(
            background: _pinBackground(context),
            foreground: _pinForeground(context),
            ratio: MediaQuery.devicePixelRatioOf(context),
        );
        final brightness = Theme.of(context).brightness.name;

        // The pin is painted at the device's pixel scale and Mapbox draws an annotation's
        // bitmap one image pixel to one device pixel, so it is already the right size on
        // screen. Dividing by the ratio again drew them at half.
        const iconSize = 1.0;

        try {
            final camera = await map.getCameraState();
            if (!mounted || _map != map) return;
            // Kept for the hit test, which has nothing else to go on until the camera first
            // moves — and a press that lands before any pan still has to find its pin.
            _camera = camera;
            final zoomNow = atZoom ?? camera.zoom.toDouble();
            final latNow = atLatitude ?? camera.center.coordinates.lat.toDouble();
            final lngNow = atLongitude ?? camera.center.coordinates.lng.toDouble();
            final markers = _onScreen(
                _cluster(placed, radiusMetres: clusterRadiusMetres(zoom: zoomNow, latitude: latNow)),
                zoom: zoomNow,
                centreLatitude: latNow,
                centreLongitude: lngNow,
            );

            // Nothing to do if the map is already showing exactly this. Without the check, a
            // rebuild — the rail scrolling a card into view sends a stream of them — cleared
            // the pins and painted them again for no reason, which shows as a flicker and, if
            // another draw lands in the gap, as a map with no pins at all.
            final signature = [
                widget.currency,
                widget.selectedId ?? '',
                brightness,
                painter.ratio,
                t.localeName,
                for (final marker in markers) ...[
                    marker.hotels.map((h) => h.id).join('+'),
                    marker.hotels.first.fromRate,
                    marker.hotels.first.currency,
                    marker.cover,
                    marker.latitude,
                    marker.longitude,
                ],
            ].join('|');
            if (signature == _drawn) {
                _loadVisiblePhotos();
                return;
            }

            // What each marker's pin looks like, before any of them is painted.
            //
            // Painted once per distinct pin: expanding a cluster redraws the same pills at
            // every step, and a price does not change because the camera moved.
            final faces = markers.map((marker) {
                final badge = marker.hotels.length > 1 ? '${marker.hotels.length}' : '';
                final lines = _linesFor(marker, t);
                final chosen = marker.hotels.any((h) => h.id == widget.selectedId);
                final key = '$badge|${lines.join('~')}|$chosen|$brightness|${painter.ratio}';
                final cover = marker.cover;
                return (marker: marker, badge: badge, lines: lines, chosen: chosen,
                    key: key, cover: cover, photoKey: cover == null ? null : '$key|$cover');
            }).toList();

            // Every pin this draw is missing, painted at once rather than one after another.
            //
            // Measured opening Seoul's 91-pin cluster on a Note 10+: the redraw took 1293 ms,
            // 965 ms of it here — 76 pins encoded in series at about 13 ms each. The camera
            // takes 500 ms to arrive, so the pins were landing most of a second after it did,
            // and that gap is what reads as a tap not registering.
            //
            // Each paint ends in a `toImage` and a PNG encode that the engine performs off the
            // Dart isolate, so awaiting them one at a time serialises work that need not be:
            // the same pins painted together measured 381 ms, and the whole redraw 692 ms.
            //
            // Keyed, so a face shared by several markers — and there are many, since the pill
            // is a count and a price — is painted once however often it appears.
            final wanted = <String, ({String badge, List<String> lines, bool chosen})>{};
            for (final face in faces) {
                if (!_pinCache.containsKey(face.key)) {
                    wanted[face.key] = (badge: face.badge, lines: face.lines, chosen: face.chosen);
                }
            }
            await Future.wait([
                for (final want in wanted.entries)
                    painter
                        .paint(badge: want.value.badge, lines: want.value.lines, selected: want.value.chosen)
                        .then((pin) => _pinCache[want.key] = pin),
            ]);

            if (!mounted || _map != map) return;

            // Each pin keyed by what it is: where it stands and which picture it carries. Two
            // redraws that would draw the same pin in the same place produce the same key, and
            // that pin is then never touched again.
            final wantOptions = <String, PointAnnotationOptions>{};
            final wantFace = <String, int>{};
            final hit = <({_Marker marker, Size size})>[];
            for (var i = 0; i < faces.length; i++) {
                final face = faces[i];
                final marker = face.marker;
                final pin = _pinCache[face.key]!;
                hit.add((marker: marker, size: pin.size));
                final photo = face.photoKey == null ? null : _photoCache[face.photoKey];
                final drawKey = '${marker.latitude},${marker.longitude}|${face.key}|${photo == null ? '' : face.photoKey}';
                if (wantOptions.containsKey(drawKey)) continue;
                wantFace[drawKey] = i;
                wantOptions[drawKey] = PointAnnotationOptions(
                    geometry: Point(coordinates: mb.Position(marker.longitude, marker.latitude)),
                    image: photo ?? pin.bytes,
                    // The pin stands on its coordinate rather than over it.
                    iconAnchor: IconAnchor.BOTTOM,
                    iconSize: iconSize,
                    // The chosen pin draws over its neighbours.
                    symbolSortKey: marker.hotels.any((h) => h.id == widget.selectedId) ? 2 : 1,
                );
            }

            final generation = ++_pinGeneration;
            _pendingPhotos.clear();

            // What is already right stays. Only the rest is sent.
            final keep = <String, PointAnnotation>{};
            final stale = <PointAnnotation>[];
            _live.forEach((key, annotation) {
                if (wantOptions.containsKey(key)) {
                    keep[key] = annotation;
                } else {
                    stale.add(annotation);
                }
            });
            final addKeys = [for (final key in wantOptions.keys) if (!keep.containsKey(key)) key];

            if (stale.isNotEmpty) await pins.deleteMulti(stale);
            if (!mounted || _map != map) return;
            final created = addKeys.isEmpty
                ? const <PointAnnotation?>[]
                : await pins.createMulti([for (final key in addKeys) wantOptions[key]!]);
            if (!mounted || _map != map) return;

            final live = <String, PointAnnotation>{...keep};
            for (var i = 0; i < created.length && i < addKeys.length; i++) {
                final annotation = created[i];
                if (annotation != null) live[addKeys[i]] = annotation;
            }
            _live = live;

            // Queued over every pin that still wants a photograph, not only the ones just
            // created: a pin that was kept because its pill is unchanged may never have been
            // given its picture, and clearing the queue above would otherwise strand it.
            live.forEach((key, annotation) {
                final i = wantFace[key];
                if (i == null) return;
                final face = faces[i];
                final cover = face.cover;
                final photoKey = face.photoKey;
                if (cover == null || photoKey == null || _photoCache.containsKey(photoKey)) return;
                _pendingPhotos.add((marker: face.marker, size: hit[i].size, load: () async {
                    final info = await loadHotelMapPhoto(cover, HotelImageSize.pin);
                    if (info == null) return;
                    try {
                        if (generation != _pinGeneration) return;
                        final pin = await painter.paint(
                            badge: '', lines: face.lines, selected: face.chosen, photo: info.image,
                        );
                        if (generation != _pinGeneration) return;
                        if (_photoCache.length >= 128) _photoCache.remove(_photoCache.keys.first);
                        _photoCache[photoKey] = pin.bytes;
                        // A generated iconImage ID from Android overrides a supplied bitmap.
                        annotation.iconImage = null;
                        annotation.image = pin.bytes;
                        await pins.update(annotation);
                    } finally {
                        info.dispose();
                    }
                }));
            });
            _hit = hit;
            _drawn = signature;
            _loadVisiblePhotos();
        } finally {
            _drawing = false;
            if (_again) {
                _again = false;
                unawaited(_redraw());
            }
        }
    }

    void _loadVisiblePhotos() {
        final view = Offset.zero & _size;
        while (_photoWorkers < _photoWorkerLimit) {
            final i = _pendingPhotos.indexWhere((job) =>
                _pinRect(job.marker, job.size)?.overlaps(view) ?? false);
            if (i < 0) return;
            final job = _pendingPhotos.removeAt(i);
            _photoWorkers++;
            unawaited(job.load().whenComplete(() {
                _photoWorkers--;
                if (mounted) _loadVisiblePhotos();
            }));
        }
    }

    /// What a pin says: a cluster names how many and the cheapest of them, a single stay just
    /// its price. A cluster with no price yet says it is still checking, rather than naming a
    /// count that cannot be booked.
    List<String> _linesFor(_Marker marker, AppLocalizations t) {
        final cheapest = marker.hotels.first;
        final shown = exchangeRates.convertForDisplay(
            cheapest.fromRate,
            cheapest.currency,
            widget.currency,
        );
        final price = formatMoney(shown.amount, shown.currency);

        if (marker.hotels.length == 1) return [price];
        return [t.search_v2_clusterHotels(marker.hotels.length), t.search_v2_clusterFrom(price)];
    }

    /// The markers near enough to the camera to be worth drawing.
    ///
    /// A city search holds every stay in it, and expanding a cluster used to paint and send
    /// all of them — 41 pins and 434KB for a tap that changed what a dozen of them showed.
    /// A pin off the edge of the screen costs exactly as much to encode and marshal as one in
    /// the middle of it and is worth nothing until the map is panned, at which point the idle
    /// redraw draws it.
    ///
    /// The margin is generous on purpose: a pin is anchored at its foot and can be wide, and a
    /// short pan should reveal stays that are already there rather than a blank edge waiting
    /// for a redraw. Projected against the camera being flown *to*, not the one being flown
    /// from, for the same reason the clustering is.
    List<_Marker> _onScreen(
        List<_Marker> markers, {
        required double zoom,
        required double centreLatitude,
        required double centreLongitude,
    }) {
        if (_size == Size.zero) return markers;
        const margin = 320.0;
        final bounds = Rect.fromLTWH(
            -margin, -margin, _size.width + margin * 2, _size.height + margin * 2);
        return [
            for (final marker in markers)
                if (bounds.contains(offsetOnMap(
                    longitude: marker.longitude,
                    latitude: marker.latitude,
                    centreLongitude: centreLongitude,
                    centreLatitude: centreLatitude,
                    zoom: zoom,
                    view: _size,
                )))
                    marker,
        ];
    }

    /// Stays within [radiusMetres] of one another become one marker, cheapest first.
    List<_Marker> _cluster(List<Hotel> placed, {required double radiusMetres}) => [
        for (final group in groupNearbyStays(placed, radiusMetres: radiusMetres))
            _Marker(
                // The cluster sits on the stays it stands for, not on whichever came first.
                latitude: group.map((h) => h.latitude!).reduce((a, b) => a + b) / group.length,
                longitude: group.map((h) => h.longitude!).reduce((a, b) => a + b) / group.length,
                hotels: group,
            ),
    ];

    /// The headless grouping: no camera, so the stays are spread over the box as they lie and
    /// grouped at a fixed distance.
    List<_Marker> _clusterFlat(List<Hotel> placed) =>
        placed.isEmpty ? const [] : _cluster(placed, radiusMetres: 400);

    Color _pinBackground(BuildContext context) =>
        Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1A1A1A)
            : const Color(0xFFFFFFFF);

    /// Paints the **Stay Card** and hands it to the map, or clears it.
    ///
    /// Called whenever the card's state says something has changed: a stay selected, its
    /// photograph decoded, the gallery advanced. The card is one annotation standing on the
    /// stay's own coordinate with the picture lifted clear of the pin, so from here on the map
    /// moves it and nothing in Dart has an opinion about where it is.
    void _repaintCard() {
        final cards = _cards;
        if (cards == null || _headless) return;

        final model = widget.card;
        final hotel = model?.hotel;
        if (model == null || hotel == null || hotel.latitude == null || hotel.longitude == null) {
            cards.hide();
            return;
        }

        final t = AppLocalizations.of(context)!;
        final shown = exchangeRates.convertForDisplay(hotel.fromRate, hotel.currency, widget.currency);
        cards.show(
            point: Point(coordinates: mb.Position(hotel.longitude!, hotel.latitude!)),
            text: (
                name: hotel.name,
                address: (hotel.address?.isNotEmpty ?? false) ? hotel.address! : hotel.area,
                price: '${formatMoney(shown.amount, shown.currency)}${t.hotels_perNight}',
                rating: hotel.score > 0
                    ? '${hotel.score.toStringAsFixed(1)} ${t.hotels_description_rating}'
                    : null,
            ),
            ratio: MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0),
            photos: model.photos,
            shown: model.shown,
        );
    }

    /// Eases the camera until the whole card is in view.
    ///
    /// A **Map-Locked** card cannot be nudged out from under the search bar after the fact —
    /// nudging it is the drift that locking it to the map removes. So the map moves instead,
    /// once, by exactly as much as it takes, and then holds still. Nothing happens when the
    /// card already fits, which is most presses.
    Future<void> _revealCard() async {
        final map = _map;
        final camera = _camera;
        final hotel = widget.card?.hotel;
        if (map == null || camera == null || hotel == null || _headless) return;

        final rect = _cardRect(hotel);
        if (rect == null) return;

        // What the card needs clearing on each side, in logical pixels: the search bar at the
        // top, the gutter everywhere else.
        var dx = 0.0;
        var dy = 0.0;
        if (rect.top < widget.topInset + mapGutter) dy = rect.top - widget.topInset - mapGutter;
        if (rect.left < mapGutter) dx = rect.left - mapGutter;
        if (rect.right > _size.width - mapGutter) dx = rect.right - _size.width + mapGutter;
        if (dx == 0 && dy == 0) return;

        // Moving the camera by a screen offset: the centre takes the place of the point that
        // many pixels away from it, which is the same projection read backwards.
        final world = 512 * math.pow(2, camera.zoom).toDouble();
        final centre = camera.center.coordinates;
        final lng = centre.lng.toDouble() + dx / world * 360;

        final y = (0.5 -
                math.log((1 + math.sin(centre.lat.toDouble() * math.pi / 180)) /
                        (1 - math.sin(centre.lat.toDouble() * math.pi / 180))) /
                    (4 * math.pi)) *
            world;
        final lat = math.atan(_sinh(math.pi * (1 - 2 * (y + dy) / world))) * 180 / math.pi;

        await map.flyTo(
            CameraOptions(center: Point(coordinates: mb.Position(lng, lat))),
            MapAnimationOptions(duration: 220),
        );
    }

    static double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;

    /// Where a coordinate sits on screen, worked out from a camera already in hand.
    ///
    /// Web Mercator, which is what the map itself draws with. Exact while bearing and pitch
    /// are zero, which `_onMapCreated` makes certain of.
    Offset? _projectWith(CameraState camera, Hotel hotel) {
        if (_size == Size.zero) return null;
        final centre = camera.center.coordinates;
        return offsetOnMap(
            longitude: hotel.longitude!,
            latitude: hotel.latitude!,
            centreLongitude: centre.lng.toDouble(),
            centreLatitude: centre.lat.toDouble(),
            zoom: camera.zoom,
            view: _size,
        );
    }

    Color _pinForeground(BuildContext context) =>
        Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFFF8FAFC)
            : const Color(0xFF0F172A);

    @override
    Widget build(BuildContext context) {
        final dark = Theme.of(context).brightness == Brightness.dark;

        return LayoutBuilder(
            builder: (context, box) {
                _size = box.biggest;

                if (_headless) return _HeadlessMap(markers: _flat, size: _size, dark: dark, map: this);

                return Stack(fit: StackFit.expand, children: [
                    MapWidget(
                        key: ValueKey('stay-map-${dark ? 'dark' : 'light'}'),
                        styleUri: dark ? MapboxStyles.DARK : MapboxStyles.LIGHT,
                        onMapCreated: _onMapCreated,
                        onMapIdleListener: (_) => _redraw(),
                        // The native renderer positions the card. This projection is for hit testing.
                        onCameraChangeListener: (event) => _camera = event.cameraState,
                    ),
                    // Hit-test the arrows before the platform view. Both recognise taps
                    // on release, so the first entrant wins. A translucent detector with
                    // no child also lets the map enter the arena and take drags.
                    RawGestureDetector(
                        behavior: HitTestBehavior.translucent,
                        excludeFromSemantics: true,
                        gestures: {
                            _GalleryTap: GestureRecognizerFactoryWithHandlers<_GalleryTap>(
                                () => _GalleryTap(_galleryStep),
                                (tap) => tap.onTapUp = (details) {
                                    final step = _galleryStep(details.localPosition);
                                    if (step != 0) widget.card?.page(step);
                                },
                            ),
                        },
                    ),
                ]);
            },
        );
    }
}

/// Arrows answer on pointer-up without waiting for Mapbox to rule out a double tap.
/// A drag rejects the recognizer, so the native map can still handle it.
class _GalleryTap extends TapGestureRecognizer {
    _GalleryTap(this.stepAt);
    final int Function(Offset) stepAt;

    @override
    bool isPointerAllowed(PointerDownEvent event) =>
        stepAt(event.localPosition) != 0 && super.isPointerAllowed(event);
}

/// The map's stand-in under `flutter test`: the same pins, laid out over a plain ground.
class _HeadlessMap extends StatelessWidget {
    const _HeadlessMap({required this.markers, required this.size, required this.dark, required this.map});

    final List<_Marker> markers;
    final Size size;
    final bool dark;
    final _StayMapState map;

    @override
    Widget build(BuildContext context) {
        final lats = markers.map((m) => m.latitude);
        final lngs = markers.map((m) => m.longitude);
        final minLat = lats.isEmpty ? 0.0 : lats.reduce(math.min);
        final maxLat = lats.isEmpty ? 0.0 : lats.reduce(math.max);
        final minLng = lngs.isEmpty ? 0.0 : lngs.reduce(math.min);
        final maxLng = lngs.isEmpty ? 0.0 : lngs.reduce(math.max);

        const place = _headlessPlace;

        return Stack(
            children: [
                Positioned.fill(
                    child: ColoredBox(color: dark ? const Color(0xFF0B1222) : const Color(0xFFE8EDF2)),
                ),
                for (final marker in markers)
                    Positioned(
                        left: place(marker.longitude, minLng, maxLng, size.width),
                        top: size.height - place(marker.latitude, minLat, maxLat, size.height),
                        child: FractionalTranslation(
                            translation: const Offset(-0.5, -1),
                            child: GestureDetector(
                                onTap: () => map.widget.onSelect(marker.hotels.first),
                                child: _HeadlessPin(marker: marker, map: map),
                            ),
                        ),
                    ),
            ],
        );
    }
}

class _HeadlessPin extends StatelessWidget {
    const _HeadlessPin({required this.marker, required this.map});

    final _Marker marker;
    final _StayMapState map;

    @override
    Widget build(BuildContext context) {
        final lines = map._linesFor(marker, AppLocalizations.of(context)!);
        final active = marker.hotels.any((h) => h.id == map.widget.selectedId);

        // Tappable, because the card over a pin is now what this screen is for and a stand-in
        // map that cannot be tapped leaves that whole interaction — open, swap, route — with
        // no automated cover. On a device the annotation carries the tap; here the widget
        // does, and both end at `onSelect`.
        //
        // A cluster selects its cheapest rather than zooming: there is no camera here to fly,
        // and `_onMarkerTap` already falls back to exactly that when stays share a point.
        return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => map.widget.onSelect(marker.hotels.first),
            child: marker.hotels.length > 1
                ? ClusterPin(count: marker.hotels.length, priceLabel: lines.last, active: active)
                : HotelPin(name: marker.hotels.first.name, priceLabel: lines.first, photo: marker.cover, active: active),
        );
    }
}

class _Marker {
    const _Marker({required this.latitude, required this.longitude, required this.hotels});

    final double latitude;
    final double longitude;

    /// One stay, or several drawn as one. Cheapest first.
    final List<Hotel> hotels;

    String? get cover => hotels.length == 1
        ? hotels.first.images.where((url) => url.trim().isNotEmpty).firstOrNull
        : null;
}

/// Stays grouped so that none is drawn on top of another, and every stay is in exactly one
/// group. Public because the counts it produces are what a traveller reads off the map.
///
/// Greedy and seeded in list order, which is enough for a few hundred stays and keeps the
/// grouping stable between redraws at one zoom. Zooming changes [radiusMetres], so a group
/// that held two stays at one zoom holds one at the next — and its neighbours part at the same
/// time, which is why expanding a pin marked "2" can leave four pins in view. They are not
/// that pin's four; they are its two and its neighbour's two, no longer overlapping.
List<List<Hotel>> groupNearbyStays(List<Hotel> stays, {required double radiusMetres}) {
    final taken = List.filled(stays.length, false);
    final groups = <List<Hotel>>[];

    for (var i = 0; i < stays.length; i++) {
        if (taken[i]) continue;
        taken[i] = true;
        final group = <Hotel>[stays[i]];

        for (var j = i + 1; j < stays.length; j++) {
            if (taken[j]) continue;
            if (metresBetweenStays(stays[i], stays[j]) > radiusMetres) continue;
            taken[j] = true;
            group.add(stays[j]);
        }

        group.sort((a, b) => a.fromRate.compareTo(b.fromRate));
        groups.add(group);
    }

    return groups;
}

/// Where a coordinate falls on a map of [view] pointed at a centre, in logical pixels from
/// the view's top left.
///
/// Web Mercator, which is what the map itself draws with: the world is 512 logical pixels
/// square at zoom 0 and doubles with every zoom level, so a coordinate's distance from the
/// camera's centre in that square is its distance from the middle of the view. Exact for a
/// north-up map with no pitch, which is the only kind this screen allows.
///
/// Public because it is the whole of the card's placement during a pan, and a projection that
/// is a pixel out is a card that does not sit on its pin.
Offset offsetOnMap({
    required double longitude,
    required double latitude,
    required double centreLongitude,
    required double centreLatitude,
    required double zoom,
    required Size view,
}) {
    final world = 512 * math.pow(2, zoom).toDouble();

    double atLng(double lng) => (lng + 180) / 360 * world;
    double atLat(double lat) {
        // Mercator runs to infinity at the poles; the map stops where the square does.
        final sin = math.sin(lat.clamp(-85.05112878, 85.05112878) * math.pi / 180);
        return (0.5 - math.log((1 + sin) / (1 - sin)) / (4 * math.pi)) * world;
    }

    var dx = atLng(longitude) - atLng(centreLongitude);
    // The short way round. Without this a stay on the far side of the antimeridian from the
    // camera is a world away instead of a few pixels.
    if (dx > world / 2) dx -= world;
    if (dx < -world / 2) dx += world;

    return Offset(
        view.width / 2 + dx,
        view.height / 2 + (atLat(latitude) - atLat(centreLatitude)),
    );
}

/// Metres between two stays, flat-earth — accurate enough at the distances a cluster cares
/// about and far cheaper than a great-circle for a list this size.
double metresBetweenStays(Hotel a, Hotel b) {
    const metresPerDegree = 111320.0;
    final dLat = (a.latitude! - b.latitude!) * metresPerDegree;
    final dLng = (a.longitude! - b.longitude!) *
        metresPerDegree *
        math.cos((a.latitude! + b.latitude!) / 2 * math.pi / 180);
    return math.sqrt(dLat * dLat + dLng * dLng);
}
