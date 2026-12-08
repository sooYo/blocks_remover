//  storefront_driver.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final output = Directory(
    Platform.environment['STACK_SCREENSHOTS'] ?? 'build/screenshots',
  );
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      await output.create(recursive: true);
      await File('${output.path}/$name.png').writeAsBytes(bytes);
      return true;
    },
  );
}
