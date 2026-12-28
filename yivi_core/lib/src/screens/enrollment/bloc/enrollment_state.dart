part of "enrollment_bloc.dart";

abstract class EnrollmentState {}

class EnrollmentChoosePin extends EnrollmentState {}

class EnrollmentConfirmPin extends EnrollmentState {
  final bool confirmationFailed;

  EnrollmentConfirmPin({this.confirmationFailed = false});
}

class EnrollmentAcceptTerms extends EnrollmentState {
  final bool isAccepted;

  EnrollmentAcceptTerms({this.isAccepted = false});
}

class Enrolling extends EnrollmentState {}

class EnrollmentSuccess extends EnrollmentState {}

class EnrollmentFailed extends EnrollmentState {
  final SessionError error;

  EnrollmentFailed({required this.error});
}

class EnrollmentRetry extends EnrollmentState {}

class EnrollmentCompleted extends EnrollmentState {}
