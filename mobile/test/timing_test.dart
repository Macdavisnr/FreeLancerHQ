import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/core/timing.dart';

// testWidgets runs on a fake clock: t.pump(duration) moves time forward exactly.
void main() {
  testWidgets('atLeast pads a fast answer to the minimum', (t) async {
    int? result;
    atLeast(Future.value(42)).then((v) => result = v);
    await t.pump(const Duration(milliseconds: 650));
    expect(result, isNull);
    await t.pump(const Duration(milliseconds: 60));
    expect(result, 42);
  });

  testWidgets('atLeast throws the error, but only after the minimum', (t) async {
    Object? error;
    atLeast(Future<int>.error('Incorrect email or password.')).then<void>((_) {}, onError: (Object e) => error = e);
    await t.pump(const Duration(milliseconds: 650));
    expect(error, isNull);
    await t.pump(const Duration(milliseconds: 60));
    expect(error, 'Incorrect email or password.');
  });

  testWidgets('atLeast does not delay a slow answer any further', (t) async {
    int? result;
    atLeast(Future.delayed(const Duration(seconds: 2), () => 7)).then((v) => result = v);
    await t.pump(const Duration(seconds: 2));
    expect(result, 7);
  });
}
