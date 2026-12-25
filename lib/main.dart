import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/store.dart';
import 'ui/theme.dart';

void main() {
  // The web preview picks a look with ?platform=ios or ?platform=android, and can open the practice group with ?demo.
  TargetPlatform? platform;
  var demo = false;
  if (kIsWeb) {
    final q = Uri.base.queryParameters;
    platform = switch (q['platform']) {
      'ios' => TargetPlatform.iOS,
      'android' => TargetPlatform.android,
      _ => null,
    };
    demo = q.containsKey('demo');
    iosFontForTests = 'Inter';
  }
  final container = ProviderContainer();
  if (demo) container.read(groupProvider.notifier).openDemo();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: ImaraApp(platform: platform),
    ),
  );
}
