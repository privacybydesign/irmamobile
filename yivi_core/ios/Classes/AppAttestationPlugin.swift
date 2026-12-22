import CryptoKit
import DeviceCheck
import Flutter

/// Proves to a backend that a request comes from this app on a real device, with
/// App Attest: Apple signs a certificate for a fresh key, which states the data it
/// was made for and which app asked for it.
public class AppAttestationPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "yivi.app/app_attestation", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(AppAttestationPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "attest", let data = call.arguments as? String else {
      result(FlutterMethodNotImplemented)
      return
    }
    let service = DCAppAttestService.shared
    guard service.isSupported else {
      result(AppAttestationPlugin.failed("App Attest is not supported on this device"))
      return
    }
    let hash = Data(SHA256.hash(data: Data(data.utf8)))
    // A new key for every attestation, so the backend has no keys to keep.
    service.generateKey { keyId, error in
      guard let keyId = keyId else {
        DispatchQueue.main.async { result(AppAttestationPlugin.failed(error)) }
        return
      }
      service.attestKey(keyId, clientDataHash: hash) { attestation, error in
        DispatchQueue.main.async {
          if let attestation = attestation {
            result(["ios_attestation": attestation.base64EncodedString()])
          } else {
            result(AppAttestationPlugin.failed(error))
          }
        }
      }
    }
  }

  private static func failed(_ reason: Any?) -> FlutterError {
    FlutterError(
      code: "attestation_failed", message: reason.map { "\($0)" }, details: nil)
  }
}
