import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  const Failure(this.message);
  final String message;

  @override
  List<Object?> get props => [message];
}

class EnterValidAmountFailure extends Failure {
  const EnterValidAmountFailure([super.message = 'Enter a valid positive amount']);
}

class EnterValidNameFailure extends Failure {
  const EnterValidNameFailure([super.message = 'Enter a valid name']);
}

class EnterValidAccountNameFailure extends Failure {
  const EnterValidAccountNameFailure([super.message = 'Enter a valid account name']);
}

class SelectAccountFailure extends Failure {
  const SelectAccountFailure([super.message = 'Select an account']);
}

class SelectCategoryFailure extends Failure {
  const SelectCategoryFailure([super.message = 'Select a category']);
}

class FromAndToAccountSameFailure extends Failure {
  const FromAndToAccountSameFailure([
    super.message = 'Source and destination accounts cannot be the same',
  ]);
}

class SplitMismatchFailure extends Failure {
  const SplitMismatchFailure([
    super.message = 'Split line items must equal the transaction total',
  ]);
}

class StorageErrorFailure extends Failure {
  const StorageErrorFailure(super.message);
}

class BackupFailure extends Failure {
  const BackupFailure(super.message);
}

class NotFoundFailure extends Failure {
  const NotFoundFailure([super.message = 'Record not found']);
}
