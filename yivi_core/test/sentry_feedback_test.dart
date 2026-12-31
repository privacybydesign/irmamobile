import "package:flutter_test/flutter_test.dart";
import "package:sentry_flutter/sentry_flutter.dart";
import "package:yivi_core/src/sentry/sentry.dart";

/// Keeps what Sentry would send, so a test can look at it.
class _RecordingTransport implements Transport {
  final envelopes = <SentryEnvelope>[];

  @override
  Future<SentryId?> send(SentryEnvelope envelope) async {
    envelopes.add(envelope);
    return envelope.header.eventId;
  }
}

/// Starts Sentry without the native side and with the app's own check on what
/// may leave the device.
Future<_RecordingTransport> _startSentry() async {
  final transport = _RecordingTransport();
  await Sentry.init((options) {
    options.dsn = "https://key@example.invalid/1";
    options.transport = transport;
    keepOnDeviceWithoutPermission(options);
  });
  return transport;
}

/// What the user writes in the feedback box of the review prompt belongs under
/// User Feedback in Sentry, and falls under the same opt-in as error reports.
void main() {
  tearDown(() async {
    await Sentry.close();
    setReportErrorsForTesting(false);
  });

  test("feedback is sent as feedback, not as an event", () async {
    setReportErrorsForTesting(true);
    final transport = await _startSentry();

    await sendFeedback("too many steps");

    final item = transport.envelopes.single.items.single;
    expect(item.header.type, "feedback");
    final event = item.originalObject as SentryEvent;
    expect(event.contexts.feedback?.message, "too many steps");
  });

  test("feedback stays on the device of a user who did not opt in", () async {
    setReportErrorsForTesting(false);
    final transport = await _startSentry();

    await sendFeedback("too many steps");

    expect(transport.envelopes, isEmpty);
  });

  test("feedback the user asks to send goes out without the opt-in, and "
      "Sentry is closed again", () async {
    setReportErrorsForTesting(false);
    late _RecordingTransport transport;
    final sentry = SentryLifecycle(
      isEnabled: () => Sentry.isEnabled,
      start: () async => transport = await _startSentry(),
      close: Sentry.close,
    );

    await sendUserInitiated(
      () => sendFeedback("too many steps"),
      sentry: sentry,
    );

    expect(transport.envelopes.single.items.single.header.type, "feedback");
    expect(Sentry.isEnabled, isFalse);
  });
}
