import "../../models/session.dart";

sealed class EnrollmentState {}

/// The welcome page: what Yivi is, and Get started.
class EnrollmentWelcome extends EnrollmentState {}

/// The terms, "Before you start": the terms of use and the privacy policy to
/// read, and Accept and continue.
class EnrollmentTerms extends EnrollmentState {}

/// Error reports, "Help improve Yivi?": share error reports, or don't.
class EnrollmentErrorReports extends EnrollmentState {}

class EnrollmentChoosePin extends EnrollmentState {}

class EnrollmentConfirmPin extends EnrollmentState {}

/// The page that offers Face ID, Touch ID or the fingerprint.
class EnrollmentBiometric extends EnrollmentState {}

/// Waiting for the account, after the last step.
class Enrolling extends EnrollmentState {}

class EnrollmentFailed extends EnrollmentState {
  final SessionError error;

  EnrollmentFailed({required this.error});
}

class EnrollmentCompleted extends EnrollmentState {}
