import 'failure.dart';

/// Functional result type representing either a typed [Success] value or an [Err] [Failure].
sealed class Result<T, E extends Failure> {
  const Result();

  bool get isSuccess => this is Success<T, E>;
  bool get isError => this is Err<T, E>;

  T? get valueOrNull => switch (this) {
        Success(value: final v) => v,
        Err() => null,
      };

  E? get errorOrNull => switch (this) {
        Success() => null,
        Err(error: final e) => e,
      };

  R fold<R>({
    required R Function(T value) onSuccess,
    required R Function(E error) onError,
  }) {
    return switch (this) {
      Success(value: final v) => onSuccess(v),
      Err(error: final e) => onError(e),
    };
  }

  Result<R, E> map<R>(R Function(T value) transform) {
    return switch (this) {
      Success(value: final v) => Success<R, E>(transform(v)),
      Err(error: final e) => Err<R, E>(e),
    };
  }
}

final class Success<T, E extends Failure> extends Result<T, E> {
  const Success(this.value);

  final T value;
}

final class Err<T, E extends Failure> extends Result<T, E> {
  const Err(this.error);

  final E error;
}
