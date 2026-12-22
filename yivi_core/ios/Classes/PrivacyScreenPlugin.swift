// Code originally from: https://github.com/jeroentrappers/flutter_privacy_screen

import Flutter
import UIKit

public class PrivacyScreenPlugin: NSObject, FlutterPlugin {

    static var enabled = true

    /// The window of the blur currently on screen, if there is one: a window
    /// of its own above the app's, as the capture cover has. Kept, so the one
    /// that was put up is the one taken down.
    private static var blurWindow: UIWindow?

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

    /// How many in-app flows currently want the plain blur, without the eye
    /// and the logo, in place of the privacy screen: the OS biometric prompt.
    ///
    /// The blur is not held back for that prompt as it is for the NFC sheet.
    /// On iOS 27, after the app resigned active under the Face ID prompt with
    /// nothing of its own over it, the system did not draw what the app put
    /// up the next time it resigned: the App Switcher showed the live app
    /// once, until the app had been active again. Only a full, visible cover
    /// that stays until the app is active again prevented that; a transparent
    /// one, a one-point one, a picture of the app itself, and a blur taken
    /// away when the prompt was answered did not.
    private static var plainCount = 0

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
        // the app stays resigned for as long as that UI is up, so the privacy
        // screen there covers our own UI for the whole scan. The NFC read
        // suspends it for its duration; the biometric prompt gets a plain blur
        // instead (see `plainCount`).
        // didEnterBackground is observed as well, so leaving the app during
        // such a flow is still caught: neither holds back the cover that hides
        // the app once it is in the background.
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
        // so during a suspended flow (the NFC read) the switcher card shows the
        // live screen, the scanning animation. There is no way to tell the two
        // causes of resigning apart from here.
        guard suspendCount == 0 else { return }
        addBlur(notification, plain: plainCount > 0)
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
    /// It is in the colour of the lock screen, with the privacy mark on it for
    /// the App Switcher; the mark goes as the app becomes active, so the cover
    /// turns into the lock screen without a visible change.
    private static func addReturnCover(_ notification: Notification) {
        guard returnCover == nil,
              let v = appWindow(for: notification)?.rootViewController?.view else { return }
        let cover = UIView(frame: v.bounds)
        cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        cover.backgroundColor = returnCoverColor ?? .systemBackground
        addMark(to: cover, on: cover.backgroundColor)
        v.addSubview(cover)
        returnCover = cover
        // The cover is what shows in the background: the blur's window, above
        // it, would grey it.
        removeBlur()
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

    /// The tag of the mark on a cover, to find it again.
    private static let markTag = 0x59697669

    /// Puts the privacy mark on `view`: a crossed-out eye in a blue circle in
    /// the middle (hidden from view, not locked) and the app's logo small at
    /// the bottom. It is what the App Switcher shows of the app. Light or
    /// dark by how light `background` is (the lock screen follows the app's
    /// own setting, not always the system's).
    private static func addMark(to view: UIView, on background: UIColor?) {
        let mark = PrivacyMarkView(frame: view.bounds)
        mark.tag = markTag
        mark.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        mark.dark = isDark(background)
        view.addSubview(mark)
    }

    private static func isDark(_ color: UIColor?) -> Bool {
        var white: CGFloat = 1
        color?.resolvedColor(with: UITraitCollection.current).getWhite(&white, alpha: nil)
        return white < 0.5
    }

    private static func removeReturnCover() {
        returnCover?.removeFromSuperview()
        returnCover = nil
        revealRequested = false
    }

    /// Puts the blur over the app, with the privacy mark on it, or `plain`:
    /// only the blur.
    private static func addBlur(_ notification: Notification, plain: Bool) {
        // Never stack overlays: one window is kept, so an unbalanced add would
        // leave a blur behind on screen for good.
        guard enabled, blurWindow == nil,
              let scene = appWindow(for: notification)?.windowScene else { return }
        let controller = UIViewController()
        controller.view.backgroundColor = .clear
        let blurEffectView = UIVisualEffectView(effect: UIBlurEffect(style: .light))
        blurEffectView.frame = controller.view.bounds
        blurEffectView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        // The blur is light whatever the app is: the light mark on it.
        if !plain { addMark(to: blurEffectView.contentView, on: .white) }
        controller.view.addSubview(blurEffectView)

        // Shown without being made key, as the capture cover: the app's window
        // keeps the keyboard and its first responder.
        let window = UIWindow(windowScene: scene)
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.alert.rawValue + 1)
        window.rootViewController = controller
        window.isUserInteractionEnabled = false
        window.isHidden = false
        blurWindow = window
        // Drawn now, not at the end of this turn of the run loop: the app is
        // resigning, and what the system shows of it from here on is taken
        // right after.
        CATransaction.flush()
    }

    private static func removeBlur() {
        blurWindow?.isHidden = true
        blurWindow = nil
    }

    /// The app's own window: of the scene the notification is about, or of
    /// the scene the app is shown in. Not `keyWindow`, which is deprecated
    /// under the UIScene life cycle and need not be the app's window while it
    /// resigns; the capture cover's window is never the one to blur.
    private static func appWindow(for notification: Notification) -> UIWindow? {
        let scene = (notification.object as? UIWindowScene) ?? activeScene()
        let windows = (scene?.windows ?? []).filter { $0 !== captureCoverWindow && $0 !== blurWindow && !$0.isHidden }
        return windows.first { $0.isKeyWindow }
            ?? windows.first { $0.rootViewController is FlutterViewController }
            ?? windows.first
    }

    @objc static func appResumed(_ notification:Notification) {
        // Deliberately not gated on `enabled`: disabling the privacy screen while
        // the overlay is up would otherwise strand it on screen.
        removeBlur()
        // The cover from the background stays: Flutter still shows its frame
        // from before. The app takes it away with `reveal`; the backstop is for
        // an app that never does. Its mark goes now: the cover is plain again
        // and turns into the lock screen without a visible change.
        guard let cover = returnCover else { return }
        cover.viewWithTag(markTag)?.removeFromSuperview()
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
                (PrivacyScreenPlugin.returnCover?.viewWithTag(PrivacyScreenPlugin.markTag) as? PrivacyMarkView)?
                    .dark = PrivacyScreenPlugin.isDark(color)
            }
            result(true)
            break
        // A flow that shows system UI on top of the app, which resigns the app
        // active without backgrounding it: the blur is held back for it (the
        // NFC sheet), or with `true` as argument plain, without the mark (the
        // biometric prompt). Balanced by resumePrivacyScreen with the same
        // argument; leaves the user's screenshot preference alone.
        case "suspendPrivacyScreen":
            if call.arguments as? Bool == true {
                PrivacyScreenPlugin.plainCount += 1
            } else {
                PrivacyScreenPlugin.suspendCount += 1
            }
            result(true)
            break
        case "resumePrivacyScreen":
            if call.arguments as? Bool == true {
                // The blur stays until the app is active again, a moment
                // after the prompt is answered: taken away at the answer, the
                // App Switcher showed the live app once all the same.
                PrivacyScreenPlugin.plainCount = max(0, PrivacyScreenPlugin.plainCount - 1)
            } else {
                PrivacyScreenPlugin.suspendCount = max(0, PrivacyScreenPlugin.suspendCount - 1)
            }
            result(true)
            break
        default:
            result(FlutterMethodNotImplemented)
        }
    }
}

/// What a privacy cover shows: a crossed-out eye in a blue circle in the
/// middle, and the app's logo (its launch image, when it has one) small at
/// the bottom. No words: nothing to translate, and it reads at the size of
/// an App Switcher card.
private class PrivacyMarkView: UIView {
    private static let circleSize: CGFloat = 112
    private static let iconSize: CGFloat = 60

    private let circle = UIView()
    private let logo = UIImageView(image: UIImage(named: "LaunchImage"))
    private let eye = CAShapeLayer()
    private let pupil = CAShapeLayer()
    private let gap = CAShapeLayer()
    private let slash = CAShapeLayer()

    var dark = false { didSet { applyColors() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false

        circle.layer.cornerRadius = Self.circleSize / 2
        circle.translatesAutoresizingMaskIntoConstraints = false
        addSubview(circle)

        // Drawn on a 24 pt grid, as the design's icon.
        let scale = Self.iconSize / 24
        let inset = (Self.circleSize - Self.iconSize) / 2
        var place = CGAffineTransform(translationX: inset, y: inset).scaledBy(x: scale, y: scale)
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

        let outline = UIBezierPath()
        outline.move(to: point(2.6, 12))
        outline.addCurve(to: point(12, 5.8), controlPoint1: point(4.6, 8.1), controlPoint2: point(8, 5.8))
        outline.addCurve(to: point(21.4, 12), controlPoint1: point(16, 5.8), controlPoint2: point(19.4, 8.1))
        outline.addCurve(to: point(12, 18.2), controlPoint1: point(19.4, 15.9), controlPoint2: point(16, 18.2))
        outline.addCurve(to: point(2.6, 12), controlPoint1: point(8, 18.2), controlPoint2: point(4.6, 15.9))
        outline.close()
        let ring = UIBezierPath(arcCenter: point(12, 12), radius: 2.7, startAngle: 0, endAngle: 2 * .pi, clockwise: true)
        // The line through the eye, and under it a wider one in the circle's
        // colour that cuts the eye open around it.
        let cut = UIBezierPath()
        cut.move(to: point(4.5, 3.8))
        cut.addLine(to: point(19.5, 20.2))
        let line = UIBezierPath()
        line.move(to: point(5, 4.3))
        line.addLine(to: point(19, 19.7))

        for (layer, path, width) in [(eye, outline, 2.2), (pupil, ring, 2.2), (gap, cut, 5.6), (slash, line, 2.2)] {
            layer.path = path.cgPath.copy(using: &place)
            layer.lineWidth = CGFloat(width) * scale
            layer.fillColor = UIColor.clear.cgColor
            layer.lineCap = .round
            layer.lineJoin = .round
            circle.layer.addSublayer(layer)
        }

        logo.contentMode = .scaleAspectFit
        logo.translatesAutoresizingMaskIntoConstraints = false
        addSubview(logo)

        NSLayoutConstraint.activate([
            circle.centerXAnchor.constraint(equalTo: centerXAnchor),
            circle.centerYAnchor.constraint(equalTo: centerYAnchor),
            circle.widthAnchor.constraint(equalToConstant: Self.circleSize),
            circle.heightAnchor.constraint(equalToConstant: Self.circleSize),
            logo.centerXAnchor.constraint(equalTo: centerXAnchor),
            logo.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -40),
            logo.widthAnchor.constraint(equalToConstant: 136),
            logo.heightAnchor.constraint(equalToConstant: 96),
        ])
        applyColors()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func applyColors() {
        // Yivi's sky blue under its link blue; in the dark a navy under a
        // light blue.
        let fill = dark ? UIColor(red: 0x16 / 255.0, green: 0x30 / 255.0, blue: 0x4D / 255.0, alpha: 1)
                        : UIColor(red: 0xCF / 255.0, green: 0xE4 / 255.0, blue: 0xEF / 255.0, alpha: 1)
        let ink = dark ? UIColor(red: 0xB9 / 255.0, green: 0xDB / 255.0, blue: 0xF2 / 255.0, alpha: 1)
                       : UIColor(red: 0x1D / 255.0, green: 0x4E / 255.0, blue: 0x89 / 255.0, alpha: 1)
        circle.backgroundColor = fill
        for layer in [eye, pupil, slash] { layer.strokeColor = ink.cgColor }
        gap.strokeColor = fill.cgColor
        // The logo's own light or dark drawing.
        logo.overrideUserInterfaceStyle = dark ? .dark : .light
    }
}
