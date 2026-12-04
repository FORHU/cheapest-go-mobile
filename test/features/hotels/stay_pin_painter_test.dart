import 'dart:ui' as ui;

import 'package:cheapest_go_mobile/features/hotels/components/stay_pin_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('native hotel pins crop the cover into the disc and clusters retain their count', () async {
    const painter = StayPinPainter(background: Colors.white, foreground: Colors.black, ratio: 1);
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(const Color(0xFFFF0055), BlendMode.src);
    final picture = recorder.endRecording();
    final cover = await picture.toImage(60, 30);
    addTearDown(picture.dispose);
    addTearDown(cover.dispose);

    Future<List<int>> pixels(String badge, ui.Image? photo) async {
      final pin = await painter.paint(badge: badge, lines: ['100'], selected: false, photo: photo);
      final codec = await ui.instantiateImageCodec(pin.bytes);
      final image = (await codec.getNextFrame()).image;
      final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      // The centre of the disc and a point inside its box but outside its circular edge.
      final sample = [
        data.getUint32((21 * image.width + 21) * 4),
        data.getUint32((7 * image.width + 7) * 4),
      ];
      image.dispose();
      codec.dispose();
      return sample;
    }

    final single = await pixels('', cover);
    expect(single.first, 0xFF0055FF);
    expect(single.last, isNot(single.first));
    expect(await pixels('', null), isNot(single));
    expect(await pixels('3', cover), await pixels('3', null));
  });
}
