import Flutter
import UIKit

/// Tells the app which side the top of the phone, with its camera, is on
/// while the interface is sideways: iOS keeps the camera's inset on both
/// sides, so the insets do not say. Read from the window scene (the status
/// bar's orientation is gone with scenes).
public class CameraSidePlugin: NSObject, FlutterPlugin {
  private let channel: FlutterMethodChannel

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
    UIDevice.current.beginGeneratingDeviceOrientationNotifications()
    NotificationCenter.default.addObserver(
      self, selector: #selector(turned),
      name: UIDevice.orientationDidChangeNotification, object: nil)
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "yivi.app/camera_side", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(CameraSidePlugin(channel: channel), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "cameraSide":
      result(CameraSidePlugin.cameraSide())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// The device turned: the interface follows a moment later, so the app
  /// is told once it has (also sideways to the other side, where the
  /// window keeps its size).
  @objc private func turned() {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
      self?.channel.invokeMethod("changed", arguments: CameraSidePlugin.cameraSide())
    }
  }

  static func cameraSide() -> String {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    switch scene?.interfaceOrientation {
    // The interface's orientation is named after the side the home
    // indicator's edge is on: the top of the phone is at the other side.
    case .landscapeLeft: return "right"
    case .landscapeRight: return "left"
    default: return "none"
    }
  }
}
