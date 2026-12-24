import 'package:flutter_test/flutter_test.dart';
import 'package:zero_cart/core/clock.dart';

void main() {
  test('systemClock returns a UTC DateTime', () {
    final now = systemClock();
    expect(now.isUtc, isTrue);
  });
}
