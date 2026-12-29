import 'package:cheapest_go_mobile/shared/lounges/lounges_api.dart';

Map<String, dynamic> loungeJson(
  String id, {
  String? name,
  String kind = 'lounge',
  String? terminal = 'Terminal 1',
  num? price = 35,
  String? location = 'Airside (after security) · International Departures',
  String? serves,
}) => {
  'id': id,
  'name': name ?? 'Lounge $id',
  'kind': kind,
  'terminal': terminal,
  'location': location,
  'image': null,
  'price': price == null ? null : {'amount': price, 'currency': 'USD'},
  'serves': serves,
  'url': 'https://www.loungepair.com/at/MNL/$id/',
};

AirportLounges manila() => AirportLounges.tryParse({
  'airport': 'MNL',
  'city': 'Manila',
  'lounges': [
    loungeJson('a', name: 'Pagsanjan', price: 25, terminal: 'Terminal 3', serves: 'international'),
    loungeJson('b', name: 'Mabuhay', price: 35),
    loungeJson('c', name: 'Wings', kind: 'sleep', price: 40, terminal: 'Terminal 3', location: 'Landside (before security)'),
    loungeJson('d', name: 'Sampaguita', price: null, location: null),
  ],
})!;

/// Answers with [airports] and remembers what was asked.
class FakeLoungesApi extends LoungesApi {
  FakeLoungesApi(this.airports);

  List<AirportLounges>? airports;
  final asked = <LoungesAsked>[];

  @override
  Future<List<AirportLounges>?> at(LoungesAsked asked, {bool again = false}) async {
    this.asked.add(asked);
    return airports?.where((a) => asked.airports.contains(a.airport)).toList();
  }
}
