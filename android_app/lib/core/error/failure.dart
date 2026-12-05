/// Domain-level failure hierarchy decoupled from UI and transport packages.
sealed class Failure {
  const Failure(this.message, {this.code, this.cause});

  final String message;
  final String? code;
  final Object? cause;

  @override
  String toString() => '$runtimeType(code: $code, message: $message)';
}

final class NetworkFailure extends Failure {
  const NetworkFailure(super.message, {super.code, super.cause});
}

final class RpcFailure extends Failure {
  const RpcFailure(super.message, {super.code, super.cause});
}

final class PolicyFailure extends Failure {
  const PolicyFailure(super.message, {super.code, super.cause});
}

final class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {super.code, super.cause});
}

final class UnexpectedFailure extends Failure {
  const UnexpectedFailure(super.message, {super.code, super.cause});
}
