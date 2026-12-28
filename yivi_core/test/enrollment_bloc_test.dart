import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:yivi_core/src/data/irma_bridge.dart";
import "package:yivi_core/src/data/irma_preferences.dart";
import "package:yivi_core/src/data/irma_repository.dart";
import "package:yivi_core/src/models/enrollment_events.dart";
import "package:yivi_core/src/models/event.dart";
import "package:yivi_core/src/models/session.dart";
import "package:yivi_core/src/screens/enrollment/bloc/enrollment_bloc.dart";
import "package:yivi_core/src/screens/enrollment/introduction/introduction_screen.dart";

/// Answers every registration, with a failure as long as [fails] is set.
class _EnrollBridge extends IrmaBridge {
  bool fails = false;
  final enrollEvents = <EnrollEvent>[];

  @override
  void dispatch(Event event) {
    if (event is! EnrollEvent) return;
    enrollEvents.add(event);
    addEvent(
      fails
          ? EnrollmentFailureEvent(
              schemeManagerID: event.schemeId,
              error: SessionError(errorType: "transport", info: ""),
            )
          : EnrollmentSuccessEvent(schemeManagerID: event.schemeId),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _EnrollBridge bridge;
  late EnrollmentBloc bloc;

  Future<void> send(EnrollmentBlocEvent event) async {
    bloc.add(event);
    await pumpEventQueue();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await IrmaPreferences.fromInstance(
      mostRecentTermsUrlNl: "",
      mostRecentTermsUrlEn: "",
    );
    bridge = _EnrollBridge();
    final repo = IrmaRepository(client: bridge, preferences: preferences);
    addTearDown(repo.close);
    bloc = EnrollmentBloc(language: "en", repo: repo);
    addTearDown(bloc.close);

    for (var i = 0; i < IntroductionScreen.introductionSteps.length; i++) {
      await send(EnrollmentNextPressed());
    }
    await send(EnrollmentTermsUpdated(isAccepted: true));
    await send(EnrollmentNextPressed());
    await send(EnrollmentPinChosen("12345"));
    expect(bloc.state, isA<EnrollmentConfirmPin>());
  });

  test("confirming the PIN registers the app without an e-mail", () async {
    await send(EnrollmentPinConfirmed("12345"));

    expect(bloc.state, isA<EnrollmentCompleted>());
    expect(bridge.enrollEvents.single.pin, "12345");
    expect(bridge.enrollEvents.single.email, "");
  });

  test("a PIN that does not match does not register the app", () async {
    await send(EnrollmentPinConfirmed("54321"));

    expect(bloc.state, isA<EnrollmentConfirmPin>());
    expect(bridge.enrollEvents, isEmpty);
  });

  test("a failed registration can be retried with the same PIN", () async {
    bridge.fails = true;
    await send(EnrollmentPinConfirmed("12345"));
    expect(bloc.state, isA<EnrollmentFailed>());

    bridge.fails = false;
    await send(EnrollmentRetried());
    expect(bloc.state, isA<EnrollmentCompleted>());
    expect(bridge.enrollEvents.last.pin, "12345");
  });

  test("back after a failed registration leads to choosing a PIN", () async {
    bridge.fails = true;
    await send(EnrollmentPinConfirmed("12345"));
    await send(EnrollmentPreviousPressed());

    expect(bloc.state, isA<EnrollmentChoosePin>());
  });
}
