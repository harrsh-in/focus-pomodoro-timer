import 'package:flutter_test/flutter_test.dart';

// [value] when there is one. Fails the test when it is null.
T present<T extends Object>(T? value) =>
    value ?? (throw TestFailure('Expected a $T, got null'));
