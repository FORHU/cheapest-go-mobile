import 'dart:async';
import 'dart:ui';
import 'package:cheapest_go_mobile/shared/lib/client_events.dart';

import 'package:flutter/material.dart';

import 'package:cheapest_go_mobile/app/app.dart';
import 'package:cheapest_go_mobile/app/startup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  clientEvents.enabled = true;
  final onError = FlutterError.onError;
  FlutterError.onError = (details) {
    clientEvents.report('exception');
    onError?.call(details);
  };
  final onAsyncError = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    clientEvents.report('rejection');
    return onAsyncError?.call(error, stack) ?? false;
  };

  // Started, not awaited. The first frame is the app's own splash, and the work that used to
  // delay it runs behind that instead — see [AppStartup], which the gate holds every route
  // on until it is done.
  unawaited(appStartup.run());

  runApp(const CheapestGoApp());
}
