import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:cheapest_go_mobile/shared/lib/env.dart';

final _random = Random.secure();
String newRequestId() {
  final bytes = List.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

class ClientEvents {
  bool enabled = false;
  DateTime _next = DateTime.fromMillisecondsSinceEpoch(0);
  /// Reports a failure, subject to three gates: whether reporting is on at all, one event
  /// every five seconds so a crash loop cannot flood, and the sample rate.
  ///
  /// `nextInt(100)` rather than `nextDouble()`: it makes both ends exact. At 100 the test is
  /// `>= 100` against a value of at most 99, so nothing is dropped; at 0 it is `>= 0`, so
  /// nothing is sent. A float comparison is right in the middle and wrong at the edges, which
  /// are the two settings anyone actually reaches for.
  void report(String kind, [String? id]) {
    if (!enabled ||
        DateTime.now().isBefore(_next) ||
        _random.nextInt(100) >= kClientEventSamplePercent) {
      return;
    }
    _next = DateTime.now().add(const Duration(seconds: 5));
    unawaited(_send(kind, id ?? newRequestId()));
  }

  Future<void> _send(String kind, String id) async {
    final client = http.Client();
    try {
      await client
          .post(
            Uri.parse('${env.webApiUrl}/api/v2/client-events'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'kind': kind,
              'surface': 'flutter',
              'requestId': id,
            }),
          )
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Reporting is independent of the original operation.
    } finally {
      client.close();
    }
  }
}

final clientEvents = ClientEvents();

class BookingWorkflows {
  final _ids = <String, String>{};
  final _checkout = <String>{};
  String? forPath(String path, String requestId) {
    final match = RegExp(
      r'^/api/v2/(hotels|flights|golf)/([^/]+)',
    ).firstMatch(path);
    if (match == null) return null;
    final product = match[1]!, action = match[2]!;
    if (action == 'search' && _checkout.remove(product)) _ids.remove(product);
    if (const {
      'prebook',
      'revalidate',
      'book',
      'create-payment',
      'confirm',
      'bookings',
    }.contains(action)) {
      _checkout.add(product);
    }
    return _ids.putIfAbsent(product, () => requestId);
  }
}

final _workflows = BookingWorkflows();

class ObservedClient extends http.BaseClient {
  ObservedClient(this.inner);
  final http.Client inner;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.origin != Uri.parse(env.webApiUrl).origin ||
        !request.url.path.startsWith('/api/v2/')) {
      return inner.send(request);
    }
    final id = newRequestId();
    request.headers['X-Request-ID'] = id;
    final workflow = _workflows.forPath(request.url.path, id);
    if (workflow != null) request.headers['X-Workflow-ID'] = workflow;
    try {
      final response = await inner.send(request);
      if (response.statusCode >= 400) clientEvents.report('http', id);
      return response;
    } catch (_) {
      clientEvents.report('network', id);
      rethrow;
    }
  }

  @override
  void close() => inner.close();
}
