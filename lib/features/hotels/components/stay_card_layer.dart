import 'dart:async';

import 'package:flutter/painting.dart' show ImageInfo;
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import 'package:cheapest_go_mobile/features/hotels/components/stay_card_painter.dart';
import 'package:cheapest_go_mobile/features/hotels/components/stay_map_card.dart';
import 'package:cheapest_go_mobile/shared/lib/hotel_image.dart';

typedef StayCardText = ({String name, String address, String price, String? rating});
typedef _Face = ({StayCardText text, double ratio, int count, int index, String? url});
typedef _Placement = ({Point point, String icon});

/// Keeps the visible card and its neighbours ready in Mapbox. A warm arrow tap sends
/// only the name of a style image across the platform channel.
class StayCardLayer {
    StayCardLayer(this._style, this._cards);

    final StyleManager _style;
    final PointAnnotationManager _cards;
    final _images = <_Face, Future<String?>>{};
    Set<_Face> _window = {};
    int _serial = 0;
    int _revision = 0;
    bool _disposed = false;
    Timer? _waiting;
    _Placement? _wanted;
    String? _visible;
    String? _writing;
    bool _updating = false;
    PointAnnotation? _annotation;

    Future<String?> _prepare(_Face face) => _images.putIfAbsent(face, () async {
        ImageInfo? photo;
        try {
            if (face.url != null) photo = await loadHotelMapPhoto(face.url!, HotelImageSize.card);
            if (_disposed || !_window.contains(face)) return null;
            final painted = await StayCardPainter(ratio: face.ratio).paint(
                name: face.text.name, address: face.text.address, price: face.text.price,
                rating: face.text.rating, photo: photo?.image, photos: face.count, shown: face.index,
                loading: face.url == null && face.count > 0,
            );
            if (_disposed || !_window.contains(face)) return null;
            final id = 'stay-card-${++_serial}';
            await _style.addStyleImage(id, face.ratio, MbxImage(
                width: (stayMapCardWidth * face.ratio).ceil(),
                height: ((stayMapCardHeight + stayMapCardPinClearance) * face.ratio).ceil(),
                data: painted.bytes,
            ), false, [], [], null);
            return id;
        } finally {
            photo?.dispose();
        }
    });

    void show({
        required Point point,
        required StayCardText text,
        required double ratio,
        required List<String> photos,
        required int shown,
    }) {
        final revision = ++_revision;
        _waiting?.cancel();
        _Face face(int index, String? url) => (
            text: text, ratio: ratio, count: photos.length, index: index, url: url,
        );
        final current = face(shown, photos.elementAtOrNull(shown));
        final placeholder = face(shown, null);
        final window = {
            current,
            if (photos.length > 1)
                for (final step in [1, -1])
                    face((shown + step) % photos.length, photos[(shown + step) % photos.length]),
        };
        _window = {...window, placeholder};
        _trim();

        bool ready = false;
        Future<void> present(_Face frame) async {
            final icon = await _prepare(frame);
            if (revision != _revision || icon == null || (ready && frame != current)) return;
            if (frame == current) {
                ready = true;
                _waiting?.cancel();
                _window = window;
            }
            _wanted = (point: point, icon: icon);
            await _update();
            _trim();
        }

        unawaited(present(current));
        if (current != placeholder) {
            _waiting = Timer(const Duration(milliseconds: 180), () => present(placeholder));
        }
        for (final neighbour in window.where((frame) => frame != current)) {
            unawaited(_prepare(neighbour));
        }
    }

    void hide() {
        _revision++;
        _waiting?.cancel();
        _window = {};
        _wanted = null;
        unawaited(_update());
        _trim();
    }

    /// Serialise only native annotation mutations. Fetches and paints can finish in any order.
    Future<void> _update() async {
        if (_updating || _disposed) return;
        _updating = true;
        try {
            do {
                final target = _wanted;
                _writing = target?.icon;
                if (target == null) {
                    if (_annotation != null) await _cards.delete(_annotation!);
                    _annotation = null;
                } else if (_annotation == null) {
                    _annotation = await _cards.create(PointAnnotationOptions(
                        geometry: target.point, iconImage: target.icon, iconAnchor: IconAnchor.BOTTOM,
                    ));
                } else {
                    _annotation!
                        ..geometry = target.point
                        ..iconImage = target.icon;
                    await _cards.update(_annotation!);
                }
                _visible = target?.icon;
                if (target == _wanted) break;
            } while (!_disposed);
        } finally {
            _writing = null;
            _updating = false;
            _trim();
        }
    }

    // An evicted image may still be on screen, or in a channel message updating the
    // annotation. Drop its native texture once both have moved to a newer image.
    final _retired = <String>{};
    void _trim() {
        for (final key in _images.keys.where((key) => !_window.contains(key)).toList()) {
            _images.remove(key)!.then((id) {
                if (_disposed || id == null) return;
                _retired.add(id);
                _releaseUnused();
            });
        }
        _releaseUnused();
    }

    void _releaseUnused() {
        if (_disposed) return;
        for (final id in _retired.toList()) {
            if (id == _visible || id == _writing || id == _wanted?.icon) continue;
            _retired.remove(id);
            unawaited(_style.removeStyleImage(id));
        }
    }

    void dispose() {
        _disposed = true;
        _revision++;
        _waiting?.cancel();
        _images.clear();
    }
}
