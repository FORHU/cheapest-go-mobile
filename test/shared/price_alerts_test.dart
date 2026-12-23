import 'package:flutter_test/flutter_test.dart';

import 'package:cheapest_go_mobile/shared/alerts/price_alerts.dart';
import 'package:cheapest_go_mobile/shared/lib/http.dart';

/// Price alerts, read and written in api-v2's own fields.
void main() {
  test('an alert reads api-v2 fields, prices that arrive as strings included', () {
    final alert = PriceAlert.fromJson({
      'id': 'a1',
      'origin': 'mnl',
      'destination': 'icn',
      'cabin_class': 'economy',
      'adults': 2,
      'is_active': true,
      'target_price': '199.50',
      'current_price': 240,
      'currency': 'php',
      'created_at': '2026-12-01T03:00:00Z',
    });

    expect(alert.origin, 'MNL');
    expect(alert.destination, 'ICN');
    expect(alert.adults, 2);
    expect(alert.targetPrice, 199.5);
    expect(alert.currentPrice, 240);
    expect(alert.currency, 'PHP');
    expect(alert.createdAt, DateTime.utc(2026, 12, 1, 3));
  });

  test('an alert watches only its own route, travellers and cabin, and only while active', () {
    final alert = PriceAlert.fromJson({
      'id': 'a1',
      'origin': 'MNL',
      'destination': 'ICN',
      'cabin_class': 'economy',
      'adults': 1,
    });

    expect(alert.watches(origin: 'mnl', destination: 'icn', adults: 1, cabin: 'economy'), isTrue);
    expect(alert.watches(origin: 'MNL', destination: 'ICN', adults: 2, cabin: 'economy'), isFalse);
    expect(alert.watches(origin: 'MNL', destination: 'ICN', adults: 1, cabin: 'business'), isFalse);
    expect(alert.watches(origin: 'ICN', destination: 'MNL', adults: 1, cabin: 'economy'), isFalse);

    final paused = PriceAlert.fromJson({'id': 'a2', 'origin': 'MNL', 'destination': 'ICN', 'is_active': false});
    expect(paused.watches(origin: 'MNL', destination: 'ICN', adults: 1, cabin: 'economy'), isFalse);
  });

  test('creating sends upper-case airport codes and the cabin in api-v2 names', () async {
    final http = _FakeHttp();
    final api = PriceAlertsApi(client: http);

    final alert = await api.create(origin: 'mnl', destination: 'icn', cabin: 'economy', adults: 2);

    expect(http.posted.single, {'origin': 'MNL', 'destination': 'ICN', 'cabin_class': 'economy', 'adults': 2});
    expect(alert.id, 'new-1');
  });

  test('the list accepts api-v2 envelope and deleting names the alert', () async {
    final http = _FakeHttp();
    final api = PriceAlertsApi(client: http);

    final alerts = await api.list();
    await api.delete('a 1');

    expect(alerts.map((a) => a.id), ['a1']);
    expect(http.deleted, ['/api/v2/price-alerts/a%201']);
  });
}

class _FakeHttp implements HttpClientAdapter {
  final posted = <Map<String, dynamic>>[];
  final deleted = <String>[];

  @override
  Future<dynamic> get(String url, {HttpRequestOptions? options}) async => {
        'success': true,
        'data': [
          {'id': 'a1', 'origin': 'MNL', 'destination': 'ICN'},
        ],
      };

  @override
  Future<dynamic> post(String url, {Object? body, HttpRequestOptions? options}) async {
    final sent = (body as Map).cast<String, dynamic>();
    posted.add(sent);
    return {
      'success': true,
      'data': {'id': 'new-1', ...sent},
    };
  }

  @override
  Future<dynamic> delete(String url, {Object? body, HttpRequestOptions? options}) async {
    deleted.add(url);
    return {'success': true};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
