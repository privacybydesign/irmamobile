import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

/// Held sideways on iOS, the side the top of the phone, with its camera,
/// is on. iOS keeps the camera's inset on both sides, so the insets do not
/// say which side is free.
enum CameraSide { left, right }

const _channel = MethodChannel("yivi.app/camera_side");

/// The camera's side now; null upright, before the platform has said, and
/// where there is no platform to ask (Android, tests).
final cameraSideProvider = NotifierProvider<CameraSideNotifier, CameraSide?>(
  CameraSideNotifier.new,
);

class CameraSideNotifier extends Notifier<CameraSide?> {
  @override
  CameraSide? build() {
    // The platform tells when the interface has turned.
    _channel.setMethodCallHandler((call) async {
      if (call.method == "changed") state = _side(call.arguments);
    });
    ref.onDispose(() => _channel.setMethodCallHandler(null));
    ask();
    return null;
  }

  /// Asks again: the window changed size, so the interface has turned.
  Future<void> ask() async {
    try {
      final side = _side(await _channel.invokeMethod<String>("cameraSide"));
      if (ref.mounted) state = side;
    } on MissingPluginException {
      // No platform to ask: unknown.
    }
  }

  static CameraSide? _side(Object? name) => switch (name) {
    "left" => CameraSide.left,
    "right" => CameraSide.right,
    _ => null,
  };
}
