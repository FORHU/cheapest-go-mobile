import 'dart:async';

import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:flutter_test/flutter_test.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import 'package:cheapest_go_mobile/features/hotels/components/stay_card_layer.dart';

class _Style extends Fake implements StyleManager {
  final images = <String>{};
  final uploaded = Completer<void>();
  final uploadGate = Completer<void>();
  final emptied = Completer<void>();
  int uploads = 0;

  @override
  Future<void> addStyleImage(String id, double scale, MbxImage image, bool sdf,
      List<ImageStretches?> x, List<ImageStretches?> y, ImageContent? content) async {
    expect(image.data, isNotEmpty);
    images.add(id);
    uploads++;
    if (uploads == 2) uploaded.complete();
    await uploadGate.future;
  }

  @override
  Future<void> removeStyleImage(String id) async {
    expect(images.remove(id), isTrue);
    if (images.isEmpty && !emptied.isCompleted) emptied.complete();
  }
}

class _Cards extends Fake implements PointAnnotationManager {
  final creates = <String>[];
  final updates = <String>[];
  int deletes = 0;

  @override
  Future<PointAnnotation> create(PointAnnotationOptions options) async {
    creates.add(options.iconImage!);
    return PointAnnotation(id: 'card', geometry: options.geometry, iconImage: options.iconImage);
  }

  @override
  Future<void> update(PointAnnotation annotation) async => updates.add(annotation.iconImage!);

  @override
  Future<void> delete(PointAnnotation annotation) async => deletes++;
}

void _show(StayCardLayer layer, int index) => layer.show(
  point: Point(coordinates: Position(127, 37)),
  text: (name: 'Hotel', address: '', price: '100', rating: null),
  ratio: 1,
  photos: const ['assets/images/rooms/r01.jpg', 'assets/images/rooms/r02.jpg'],
  shown: index,
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  test('a warm round trip switches two native images on the same annotation', () async {
    final style = _Style()..uploadGate.complete();
    final cards = _Cards();
    final layer = StayCardLayer(style, cards);
    addTearDown(layer.dispose);
    _show(layer, 0);
    await style.uploaded.future;
    await Future<void>.delayed(Duration.zero);
    final cover = cards.creates.single;
    _show(layer, 1);
    await Future<void>.delayed(Duration.zero);
    _show(layer, 0);
    await Future<void>.delayed(Duration.zero);
    expect(cards.updates, [isNot(cover), cover]);
    expect(cards.deletes, 0);
    expect(style.uploads, 2);
    layer.hide();
    await style.emptied.future;
    expect(cards.deletes, 1);
  });

  test('closing during native uploads releases both images and never reopens the card', () async {
    final style = _Style();
    final cards = _Cards();
    final layer = StayCardLayer(style, cards);
    addTearDown(layer.dispose);
    _show(layer, 0);
    await style.uploaded.future;
    layer.hide();
    style.uploadGate.complete();
    await style.emptied.future;
    expect(cards.creates, isEmpty);
  });
}
