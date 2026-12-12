import 'package:dartz/dartz.dart';
import 'package:paisa_lite/core/error/failures.dart';

abstract class UseCase<Type, Params> {
  Future<Either<Failure, Type>> call(Params params);
}

abstract class UseCaseNoFut<Type, Params> {
  Type call(Params params);
}

class NoParams {
  const NoParams();
}
