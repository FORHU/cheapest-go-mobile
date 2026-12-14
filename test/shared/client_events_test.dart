import 'package:cheapest_go_mobile/shared/lib/client_events.dart';
import 'package:cheapest_go_mobile/shared/lib/env.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('selection and payment retries share the search reference', () {
    final flow = BookingWorkflows();
    expect(flow.forPath('/api/v2/hotels/search/stream', 'a'), 'a');
    expect(flow.forPath('/api/v2/flights/search', 'b'), 'b');
    expect(flow.forPath('/api/v2/hotels/prebook', 'c'), 'a');
    expect(flow.forPath('/api/v2/hotels/create-payment', 'd'), 'a');
    expect(flow.forPath('/api/v2/hotels/search', 'e'), 'e');
  });
  test(
    'API failures carry an opaque request ID and preserve response bytes',
    () async {
      final client = ObservedClient(
        MockClient((request) async {
          expect(
            request.headers['x-request-id'],
            matches(RegExp(r'^[\da-f-]{36}$')),
          );
          return http.Response('unchanged', 503);
        }),
      );
      final response = await client.get(
        Uri.parse('${env.webApiUrl}/api/v2/hotels'),
      );
      expect(response.statusCode, 503);
      expect(response.body, 'unchanged');
    },
  );
}
