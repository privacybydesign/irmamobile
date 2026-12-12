// Code originally from: https://github.com/jeroentrappers/flutter_privacy_screen

import Flutter
import UIKit

public class PrivacyScreenPlugin: NSObject, FlutterPlugin {

    static var enabled = true

    /// The overlay currently on screen, if there is one. Kept instead of looked
    /// up again on removal: `keyWindow` is deprecated and resolves to whichever
    /// window happens to be key across all connected scenes, so adding to one
    /// view hierarchy and searching another would strand the blur on screen for
    /// the rest of the process. Weak, so it drops to nil by itself once the view
    /// is removed or its hierarchy is torn down.
    private static weak var blurView: UIVisualEffectView?

    /// The cover that hides the app from the moment it goes to the background
    /// until it is back and Flutter has drawn itself again, see `addReturnCover`.
    private static weak var returnCover: UIView?

    /// The colour of that cover: the background of the lock screen, sent by the
    /// app. Nil until then.
    private static var returnCoverColor: UIColor?

    /// The app became active again and said its first frames are drawn
    /// (`reveal`); the cover goes once one of them is on screen.
    private static var revealRequested = false

    /// Counts the returns from the background, so a backstop or a poll started
    /// on one return never takes away the cover of a later one.
    private static var returnGeneration = 0

    /// How long after becoming active the cover goes even without the app
    /// asking for it. Only reached when Dart does not answer, as after a debug
    /// hot restart: then a cover that stays for good helps nobody.
    private static let revealBackstop: TimeInterval = 3

    /// How long the cover stays after Flutter said its new frame was drawn, see
    /// `removeReturnCoverWhenDrawn`.
    private static let revealMargin: TimeInterval = 0.15

    /// The window of the cover shown while the screen is being recorded or
    /// mirrored, if it is up. Held strongly: nothing else keeps a window alive.
    private static var captureCoverWindow: UIWindow?

    /// The label on the cover, to change its text while the cover is up.
    private static weak var captureCoverLabel: UILabel?

    /// The text for the cover in the language the app is set to, sent by the app
    /// once its translations are loaded. Nil until then.
    private static var captureCoverTextFromApp: String?

    /// How many in-app flows currently need the blur held back, see
    /// `suspendPrivacyScreen`. A count rather than a flag, so overlapping flows
    /// cannot un-suspend each other.
    private static var suspendCount = 0

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "privacy_screen", binaryMessenger: registrar.messenger())
        let instance = PrivacyScreenPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)

        // register events.
        //
        // The blur goes up on willResignActive, the last moment the app is
        // reliably still on screen: swiping up and holding to open the App
        // Switcher keeps the app foreground-inactive and composites its live
        // layer tree into the card, and a UIVisualEffectView added once the app
        // is already in the background is not guaranteed to render its effect.
        //
        // willResignActive also fires for system UI drawn in front of a still
        // foregrounded app — the NFC reader sheet, the OS biometric prompt — and
        // the app stays resigned for as long as that UI is up, so blurring there
        // covers our own UI for the whole scan. Those two flows suspend the
        // privacy screen for their duration instead. didEnterBackground is
        // observed as well, so leaving the app during such a flow is still
        // caught: suspension holds back the resign-active blur, never the
        // cover that hides the app once it is in the background.
        let notificationCenter = NotificationCenter.default
        notificationCenter.addObserver(self, selector: #selector(appWillResignActive(_:)), name: UIApplication.willResignActiveNotification, object: nil)
        notificationCenter.addObserver(self, selector: #selector(appDidEnterBackground(_:)), name: UIApplication.didEnterBackgroundNotification, object: nil)
        notificationCenter.addObserver(self, selector: #selector(appResumed(_:)), name: UIApplication.didBecomeActiveNotification, object: nil)
        // The same moments for the scene, which the UIScene life cycle is
        // built on: the blur does not depend on UIKit still bridging them to
        // the application-level notifications. Whichever comes first adds the
        // blur; the other finds it there already.
        notificationCenter.addObserver(self, selector: #selector(appWillResignActive(_:)), name: UIScene.willDeactivateNotification, object: nil)
        notificationCenter.addObserver(self, selector: #selector(appDidEnterBackground(_:)), name: UIScene.didEnterBackgroundNotification, object: nil)
        notificationCenter.addObserver(self, selector: #selector(appResumed(_:)), name: UIScene.didActivateNotification, object: nil)

        // iOS has no way to keep an app out of a screen recording, AirPlay or a mirrored
        // display, like FLAG_SECURE does on Android. What it does tell us is when the
        // screen is being captured, so the app covers itself for as long as that lasts.
        notificationCenter.addObserver(self, selector: #selector(captureChanged(_:)), name: UIScreen.capturedDidChangeNotification, object: nil)
        notificationCenter.addObserver(self, selector: #selector(captureChanged(_:)), name: UIApplication.didBecomeActiveNotification, object: nil)
        notificationCenter.addObserver(self, selector: #selector(captureChanged(_:)), name: UIWindow.didBecomeKeyNotification, object: nil)
    }

    @objc static func captureChanged(_ notification: Notification) {
        updateCaptureCover()
    }

    /// Puts the cover up when the screen is captured and the privacy screen is on, and
    /// takes it down otherwise. Safe to call at any time and any number of times.
    private static func updateCaptureCover() {
        let scene = activeScene()
        guard enabled, let scene = scene, scene.screen.isCaptured else {
            captureCoverWindow?.isHidden = true
            captureCoverWindow = nil
            return
        }
        if let window = captureCoverWindow, window.windowScene === scene {
            return
        }
        captureCoverWindow?.isHidden = true

        // Opaque, unlike the blur used for the app switcher: a recording is something
        // an attacker can pause and enhance.
        let controller = UIViewController()
        let cover: UIView = controller.view
        cover.backgroundColor = .systemBackground

        let label = UILabel()
        label.text = captureCoverText()
        label.textColor = .label
        label.font = .preferredFont(forTextStyle: .body)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        cover.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: cover.layoutMarginsGuide.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: cover.layoutMarginsGuide.trailingAnchor, constant: -16),
        ])

        // A window of its own, above alerts: a subview of the app's window ends up
        // behind whatever is presented natively on top of Flutter, such as the in-app
        // browser or a share sheet. It is shown without being made key, so the app's
        // window keeps the keyboard and its first responder.
        let window = UIWindow(windowScene: scene)
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.alert.rawValue + 1)
        window.rootViewController = controller
        // Keeps VoiceOver from reaching, reading and operating the app underneath.
        window.accessibilityViewIsModal = true
        cover.accessibilityViewIsModal = true
        window.isHidden = false
        captureCoverWindow = window
        captureCoverLabel = label
        // So say why the app is gone.
        UIAccessibility.post(notification: .screenChanged, argument: label)
    }

    /// The scene the app is shown in. Looked up through the connected scenes:
    /// `keyWindow` is deprecated and unreliable under the UIScene life cycle.
    private static func activeScene() -> UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive }
            ?? scenes.first { $0.windows.contains { $0.isKeyWindow } }
            ?? scenes.first
    }

    /// Shown on the cover: the text the app sent, which follows the language set in
    /// the app. The cover can go up before the app has loaded its translations, so
    /// until then the few languages the app supports are spelled out here, picked by
    /// system language.
    private static func captureCoverText() -> String {
        if let text = captureCoverTextFromApp {
            return text
        }
        let language = Locale.preferredLanguages.first?.prefix(2) ?? "en"
        switch language {
        case "nl":
            return "Yivi is verborgen zolang je scherm wordt opgenomen of gedeeld."
        case "de":
            return "Yivi ist ausgeblendet, solange Ihr Bildschirm aufgezeichnet oder geteilt wird."
        case "fr":
            return "Yivi est masqué tant que votre écran est enregistré ou partagé."
        default:
            return "Yivi is hidden while your screen is being recorded or shared."
        }
    }

    @objc static func appWillResignActive(_ notification:Notification) {
        // Accepted gap: the App Switcher gesture also only resigns the app active,
        // so during a suspended flow the switcher card shows the live screen. That
        // screen is the NFC scanning animation, or whatever the biometric prompt
        // was raised over: the lock screen, but also Settings, or the unlocked
        // wallet behind the post-unlock opt-in dialog. For the prompt that is no
        // worse than before, when authenticate switched the privacy screen off
        // outright; for the read the card used to be blurred and now is not.
        // There is no way to tell the two causes of resigning apart from here.
        guard suspendCount == 0 else { return }
        addBlur(notification)
    }

    @objc static func appDidEnterBackground(_ notification:Notification) {
        // The cover that hides the app in the switcher is added here regardless
        // of the suspension count, so a suspension never costs it. The count
        // itself is left alone: system UI can outlive the app leaving the
        // foreground. local_auth saves its sticky state on the systemCancel iOS
        // sends when we background, and re-presents the prompt on
        // didBecomeActive with the Dart call still pending, so zeroing it here
        // would blur that second prompt.
        addReturnCover(notification)
    }

    /// Covers the app, opaquely, for as long as it is in the background and
    /// until Flutter has drawn itself again after it.
    ///
    /// The app locks after a while in the background, but only finds out when
    /// it is back. Two things would show what was open before the lock screen
    /// is drawn, were they not covered:
    ///  - the picture iOS takes of the app once this returns, which it zooms
    ///    in from when the app is opened again and shows in the App Switcher;
    ///  - Flutter's last frame. Its surface is taken down in the background
    ///    and only comes back when the app is active again, so that old frame
    ///    stays on its layer until a new one is drawn.
    ///
    /// So the cover goes up here, on the way out, whatever the screenshot
    /// setting says: at this point nobody knows how long the app will be away.
    /// It is plain, in the colour of the lock screen, so it turns into the
    /// lock screen without a visible change.
    private static func addReturnCover(_ notification: Notification) {
        guard returnCover == nil,
              let v = appWindow(for: notification)?.rootViewController?.view else { return }
        let cover = UIView(frame: v.bounds)
        cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        cover.backgroundColor = returnCoverColor ?? .systemBackground
        v.addSubview(cover)
        returnCover = cover
        revealRequested = false
        returnGeneration += 1
    }

    /// Takes the cover away once the app asked for it and Flutter has a frame
    /// on screen that was drawn after the return. `isDisplayingFlutterUI` is
    /// the sign of that frame: the engine clears it when the surface goes in
    /// the background and sets it at the first frame on the new one. Asked
    /// again every frame until then.
    ///
    /// The sign comes when the frame is handed over, which is a refresh or
    /// more before it is on the glass, and that first frame can be the old
    /// picture drawn once more. Taking the cover away right then showed the
    /// old frame for one refresh. So the cover stays for `revealMargin` after
    /// the sign: it has the colour of the lock screen, so staying a little too
    /// long cannot be seen, and going a little too early can.
    private static func removeReturnCoverWhenDrawn(generation: Int) {
        guard generation == returnGeneration, revealRequested, let cover = returnCover else { return }
        let flutter = cover.window?.rootViewController as? FlutterViewController
        if let flutter = flutter, !flutter.isDisplayingFlutterUI {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0 / 60) {
                removeReturnCoverWhenDrawn(generation: generation)
            }
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + revealMargin) {
            guard generation == returnGeneration, revealRequested else { return }
            removeReturnCover()
        }
    }

    private static func removeReturnCover() {
        returnCover?.removeFromSuperview()
        returnCover = nil
        revealRequested = false
    }

    private static func addBlur(_ notification:Notification) {
        // Never stack overlays: appResumed removes a single view, so any
        // unbalanced add would leave a blur behind on screen for good.
        //
        // The original set `v.backgroundColor = .clear` here and never put it
        // back. Dropped rather than kept: it was a permanent mutation of the root
        // view for a temporary overlay, and FlutterView covers that view, so it
        // has nothing to show either way. Not something to restore.
        guard enabled, blurView == nil,
              let v = appWindow(for: notification)?.rootViewController?.view else { return }
        let blurEffect = UIBlurEffect(style: .light)
        let blurEffectView = UIVisualEffectView(effect: blurEffect)
        //always fill the view
        blurEffectView.frame = v.bounds
        blurEffectView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        v.addSubview(blurEffectView)
        blurView = blurEffectView
    }

    /// The app's own window: of the scene the notification is about, or of
    /// the scene the app is shown in. Not `keyWindow`, which is deprecated
    /// under the UIScene life cycle and need not be the app's window while it
    /// resigns; the capture cover's window is never the one to blur.
    private static func appWindow(for notification: Notification) -> UIWindow? {
        let scene = (notification.object as? UIWindowScene) ?? activeScene()
        let windows = (scene?.windows ?? []).filter { $0 !== captureCoverWindow && !$0.isHidden }
        return windows.first { $0.isKeyWindow }
            ?? windows.first { $0.rootViewController is FlutterViewController }
            ?? windows.first
    }

    @objc static func appResumed(_ notification:Notification) {
        // Deliberately not gated on `enabled`: disabling the privacy screen while
        // the overlay is up would otherwise strand it on screen.
        blurView?.removeFromSuperview()
        blurView = nil
        // The cover from the background stays: Flutter still shows its frame
        // from before. The app takes it away with `reveal`; the backstop is for
        // an app that never does.
        guard returnCover != nil else { return }
        let generation = returnGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + revealBackstop) {
            guard generation == returnGeneration else { return }
            removeReturnCover()
        }
    }


    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "enablePrivacyScreen":
            PrivacyScreenPlugin.enabled = true;
            PrivacyScreenPlugin.updateCaptureCover()
            result(true)
            break
        case "disablePrivacyScreen":
            PrivacyScreenPlugin.enabled = false;
            PrivacyScreenPlugin.updateCaptureCover()
            result(true)
            break
        case "setCaptureCoverText":
            if let text = call.arguments as? String, !text.isEmpty {
                PrivacyScreenPlugin.captureCoverTextFromApp = text
                PrivacyScreenPlugin.captureCoverLabel?.text = text
            }
            result(true)
            break
        // The app is back from the background and has drawn itself as it is
        // now, locked or not: the cover can go.
        case "reveal":
            PrivacyScreenPlugin.revealRequested = true
            PrivacyScreenPlugin.removeReturnCoverWhenDrawn(generation: PrivacyScreenPlugin.returnGeneration)
            result(true)
            break
        case "setCoverColor":
            if let argb = (call.arguments as? NSNumber)?.uint32Value {
                let color = UIColor(
                    red: CGFloat((argb >> 16) & 0xFF) / 255,
                    green: CGFloat((argb >> 8) & 0xFF) / 255,
                    blue: CGFloat(argb & 0xFF) / 255,
                    alpha: 1)
                PrivacyScreenPlugin.returnCoverColor = color
                PrivacyScreenPlugin.returnCover?.backgroundColor = color
            }
            result(true)
            break
        // Hold back the blur for a flow that shows system UI on top of the app,
        // which resigns the app active without backgrounding it. Balanced by
        // resumePrivacyScreen; leaves the user's screenshot preference alone.
        case "suspendPrivacyScreen":
            PrivacyScreenPlugin.suspendCount += 1
            result(true)
            break
        case "resumePrivacyScreen":
            PrivacyScreenPlugin.suspendCount = max(0, PrivacyScreenPlugin.suspendCount - 1)
            result(true)
            break
        default:
            result(FlutterMethodNotImplemented)
        }
    }
}
