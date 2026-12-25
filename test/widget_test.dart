import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:auraaxon_manager/main.dart';

void main() {
  test('MyApp constructs as a StatelessWidget', () {
    const app = MyApp();
    expect(app, isA<StatelessWidget>());
  });
}
