import 'package:flutter_test/flutter_test.dart';
import 'package:sovereign_guard/core/error/failure.dart';
import 'package:sovereign_guard/core/error/result.dart';

void main() {
  group('Result', () {
    test('fold and map work cleanly for Success', () {
      const Result<int, Failure> res = Success(21);
      final doubled = res.map((v) => v * 2);

      expect(doubled.isSuccess, isTrue);
      expect(doubled.valueOrNull, 42);
      expect(doubled.errorOrNull, isNull);
      expect(
        doubled.fold(onSuccess: (v) => 'ok:$v', onError: (e) => e.message),
        'ok:42',
      );
    });

    test('fold preserves Failure for Err', () {
      const Result<int, Failure> res = Err(PolicyFailure('ExceedsDailyCap'));

      expect(res.isError, isTrue);
      expect(res.valueOrNull, isNull);
      expect(res.errorOrNull, isA<PolicyFailure>());
      expect(
        res.fold(onSuccess: (_) => 'ok', onError: (e) => e.message),
        'ExceedsDailyCap',
      );
    });
  });
}
