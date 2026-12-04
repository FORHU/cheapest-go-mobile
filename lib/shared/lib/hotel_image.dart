/// Asks the supplier's CDN for the size a surface actually shows.
///
/// None of these pictures is ours. The content sync downloads ETG's static dump — rooms,
/// descriptions, amenities and photo **addresses** — and stores the addresses; the files stay
/// on `cdn.worldota.net` and every view fetches them again. The dump gives each URL with a
/// `{size}` placeholder and the sync bakes in `1024x768` for every surface, which is right for
/// a full-bleed hero and absurd for a 34-point map pin: the same 150KB file either way.
///
/// The variants the CDN actually serves, measured rather than assumed:
///
/// | asked for   | delivered | bytes  |
/// |-------------|-----------|--------|
/// | `120x120`   | 120×120   | 6.4 KB |
/// | `240x240`   | 240×240   | 19 KB  |
/// | `x220`      | 330×220   | 25 KB  |
/// | `640x400`   | 640×400   | 69 KB  |
/// | `x500`      | 750×500   | 97 KB  |
/// | `1024x768`  | 1000×667  | 150 KB |
///
/// Anything else — `320x240`, `400x400`, `800x600` — answers 400, so the set is fixed and
/// [HotelImageSize] holds the whole of it. `1920x1080` returns the same bytes as `1024x768`;
/// the source is 1000×667 and nothing larger exists.
library;

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/painting.dart';

/// A size the CDN will actually serve. See the table above.
enum HotelImageSize {
    /// 120×120. For a map pin or any thumbnail under about 40 points.
    pin('120x120'),

    /// 240×240. For a small square thumbnail.
    thumb('240x240'),

    /// 640×400. For a card that is part of a list rather than the whole screen.
    card('640x400'),

    /// 1000×667, the largest the source holds. For anything full-bleed.
    full('1024x768');

    const HotelImageSize(this.token);

    /// What goes in the URL's `/t/<token>/` segment.
    final String token;
}

/// The same photograph at [size], when it is one of the supplier's and we can tell.
///
/// Returns [url] untouched when it is not a worldota address or does not carry a size segment:
/// hotels reach this app from more than one supplier, and a URL this does not recognise is one
/// it must not rewrite. Guessing at a stranger's path shape would turn a working photograph
/// into a 404, which is worse than a large one.
String hotelImage(String url, HotelImageSize size) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host != 'cdn.worldota.net' || !uri.path.startsWith('/t/')) return url;
    // `/t/<something>/` — the segment ETG's own `{size}` placeholder fills.
    return url.replaceFirst(RegExp(r'/t/[^/]+/'), '/t/${size.token}/');
}

/// The native map needs a decoded image. Use the same disk cache as the property page,
/// and fall back to the catalog URL if the supplier doesn't have the requested variant.
Future<ImageInfo?> loadHotelMapPhoto(String source, HotelImageSize size) async {
    for (final url in {hotelImage(source, size), source}) {
        final ImageProvider provider = url.startsWith('assets/')
            ? AssetImage(url)
            : CachedNetworkImageProvider(url);
        final resized = ResizeImage(
            provider,
            width: size == HotelImageSize.pin ? 120 : 800,
            height: size == HotelImageSize.pin ? 120 : 800,
            policy: ResizeImagePolicy.fit,
        );
        final stream = resized.resolve(ImageConfiguration.empty);
        final result = Completer<ImageInfo?>();
        late final ImageStreamListener listener;
        listener = ImageStreamListener((info, _) {
            stream.removeListener(listener);
            result.complete(info);
        }, onError: (Object error, StackTrace? stack) {
            stream.removeListener(listener);
            result.complete(null);
        });
        stream.addListener(listener);
        final info = await result.future;
        if (info != null) return info;
    }
    return null;
}
