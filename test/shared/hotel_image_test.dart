import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/shared/lib/hotel_image.dart';

/// The photographs are not ours and the sizes are not negotiable: the CDN serves six variants
/// and refuses everything else with a 400. These hold the rewrite to that set and, more
/// importantly, hold it to leaving other suppliers' URLs alone.
void main() {
    const worldota =
        'https://cdn.worldota.net/t/1024x768/content/4e/4a/4e4a800e85884f56c49c95cf1dc3f264b18814ad.JPEG';

    group('a supplier photograph', () {
        test('is asked for at the size the surface shows', () {
            expect(
                hotelImage(worldota, HotelImageSize.pin),
                'https://cdn.worldota.net/t/120x120/content/4e/4a/4e4a800e85884f56c49c95cf1dc3f264b18814ad.JPEG',
            );
            expect(hotelImage(worldota, HotelImageSize.thumb), contains('/t/240x240/'));
            expect(hotelImage(worldota, HotelImageSize.card), contains('/t/640x400/'));
            expect(hotelImage(worldota, HotelImageSize.full), contains('/t/1024x768/'));
        });

        test('keeps everything but the size segment', () {
            final out = hotelImage(worldota, HotelImageSize.pin);
            expect(out, endsWith('4e4a800e85884f56c49c95cf1dc3f264b18814ad.JPEG'));
            expect(out, startsWith('https://cdn.worldota.net/'));
            expect('/t/'.allMatches(out).length, 1, reason: 'one size segment, not two');
        });

        test('is rewritten whatever size it was stored at', () {
            // The sync bakes in 1024x768 today, but the column holds whatever it held before.
            for (final from in ['120x120', '240x240', 'x220', 'x500', '640x400', '1024x768']) {
                final url = worldota.replaceFirst('1024x768', from);
                expect(hotelImage(url, HotelImageSize.card), contains('/t/640x400/'));
            }
        });
    });

    group('anything else', () {
        test('is left exactly as it is', () {
            // Hotels reach this app from more than one supplier. A URL whose shape we do not
            // know is one we must not take apart: a wrong guess is a 404, and a photograph
            // that is merely too large still shows the room.
            const others = [
                'https://images.tgx.example/hotel/123/room.jpg',
                'https://cdn.example.com/t/1024x768/photo.jpg',
                'https://cdn.example.com/t/1024x768/photo.jpg?via=cdn.worldota.net',
                'https://cheapestgo.com/api/v2/photos/poi?name=Cafe',
                '',
            ];
            for (final url in others) {
                expect(hotelImage(url, HotelImageSize.pin), url);
            }
        });

        test('survives a worldota URL with no size segment', () {
            const odd = 'https://cdn.worldota.net/content/4e/4a/photo.JPEG';
            expect(hotelImage(odd, HotelImageSize.pin), odd);
        });
    });
}
