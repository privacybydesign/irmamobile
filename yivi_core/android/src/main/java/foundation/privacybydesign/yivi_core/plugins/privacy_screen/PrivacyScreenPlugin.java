// Code originally from: https://github.com/jeroentrappers/flutter_privacy_screen

package foundation.privacybydesign.yivi_core.plugins.privacy_screen;

import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;

import android.os.Build;
import android.app.Activity;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewTreeObserver;
import android.view.WindowManager;
public class PrivacyScreenPlugin implements MethodCallHandler, FlutterPlugin, ActivityAware {
    private Activity mainActivity;
    // Whether the window is kept out of screenshots, screen recordings and the recents
    // view. On until the app says otherwise, so the window is protected before the first
    // Flutter frame instead of only once Dart has read the user's preference.
    private boolean secure = true;

    // What the app shows in place of itself while its window does not have the
    // focus. FLAG_SECURE and hideFromRecents only blank pictures of the app; the
    // recents view shows the app it was opened from as the window itself, still
    // drawing, so that card is covered by the app.
    private PrivacyCoverView cover;
    private Integer coverColor;
    // How many flows of the app's own have system UI over it (the biometric
    // prompt), which takes the focus as well: the cover is held back for them.
    private int held = 0;
    private final ViewTreeObserver.OnWindowFocusChangeListener focusListener = this::coverWithout;
    public void onAttachedToEngine(FlutterPlugin.FlutterPluginBinding binding) {
        MethodChannel channel = new MethodChannel(binding.getBinaryMessenger(), "privacy_screen");
        channel.setMethodCallHandler(this);
    }
    public void onDetachedFromEngine(FlutterPlugin.FlutterPluginBinding binding) {
    }

    @Override
    public void onAttachedToActivity(ActivityPluginBinding binding) {
        mainActivity = binding.getActivity();
        applySecureFlag();
        hideFromRecents(mainActivity);
        mainActivity.getWindow().getDecorView().getViewTreeObserver()
                .addOnWindowFocusChangeListener(focusListener);
        protectAgainstOverlays(mainActivity);
        hideFromUntrustedAccessibilityServices(mainActivity);
    }

    // Covers the app when its window is without the focus: the recents view, the
    // notification shade, a dialog of the system. Not when screenshots are
    // allowed, as on iOS, and not under system UI the app asked for itself.
    private void coverWithout(boolean focus) {
        if (mainActivity == null) return;
        if (focus || !secure || held > 0) {
            if (cover != null) cover.setVisibility(View.GONE);
            return;
        }
        if (cover == null) {
            cover = new PrivacyCoverView(mainActivity);
            if (coverColor != null) cover.setColor(coverColor);
            mainActivity.addContentView(cover, new ViewGroup.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        }
        cover.setVisibility(View.VISIBLE);
        cover.bringToFront();
    }

    private void applySecureFlag() {
        if (mainActivity == null) return;
        if (secure) {
            mainActivity.getWindow().setFlags(WindowManager.LayoutParams.FLAG_SECURE,
                    WindowManager.LayoutParams.FLAG_SECURE);
        } else {
            mainActivity.getWindow().clearFlags(WindowManager.LayoutParams.FLAG_SECURE);
        }
    }

    // The picture Android keeps of the app for the recents view is also what it
    // shows while the app is opened again, before the app has drawn anything. The
    // app locks after a while in the background but only finds out when it is back,
    // so that picture would show what was open before the lock screen. FLAG_SECURE
    // already blanks it; this does the same when screenshots are allowed. From
    // Android 13 on; before that there is no way to do so without FLAG_SECURE.
    private static void hideFromRecents(Activity activity) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            activity.setRecentsScreenshotEnabled(false);
        }
    }

    // From Android 14 on, the content of the app is only given to accessibility services
    // that declare themselves an accessibility tool, such as TalkBack, Voice Access and
    // Switch Access, which Google Play only allows for real assistive apps. Other
    // services, which malware uses to read the screen and press buttons, get nothing.
    // The touch filter set in protectAgainstOverlays already implies this (the automatic
    // value follows it); it is set explicitly so it does not depend on that.
    private static void hideFromUntrustedAccessibilityServices(Activity activity) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            activity.getWindow().getDecorView()
                    .setAccessibilityDataSensitive(View.ACCESSIBILITY_DATA_SENSITIVE_YES);
        }
    }

    // Protects the whole app, and so the PIN keypad and the consent screens, against
    // tapjacking: another app drawing over Yivi to read or redirect the user's taps.
    //  - From Android 12 on, windows of other apps that draw over Yivi
    //    (TYPE_APPLICATION_OVERLAY) are hidden while Yivi is in the foreground. This
    //    needs the HIDE_OVERLAY_WINDOWS permission, declared in this plugin's manifest.
    //  - On every version, a touch that arrives while another window covers Yivi is
    //    dropped. Set on the decor view, it applies to every view below it, the Flutter
    //    view included, because ViewGroup.dispatchTouchEvent filters at every level.
    //    From Android 12 on the system already blocks touches through untrusted
    //    overlays, so this mostly matters for Android 8 to 11.
    private static void protectAgainstOverlays(Activity activity) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            activity.getWindow().setHideOverlayWindows(true);
        }
        activity.getWindow().getDecorView().setFilterTouchesWhenObscured(true);
    }
    @Override
    public void onDetachedFromActivity(){
        if (mainActivity != null) {
            mainActivity.getWindow().getDecorView().getViewTreeObserver()
                    .removeOnWindowFocusChangeListener(focusListener);
        }
        // The cover is a view of that activity.
        cover = null;
        mainActivity = null;
    }
    @Override
    public void onDetachedFromActivityForConfigChanges() {
        onDetachedFromActivity();
    }
    @Override
    public void onReattachedToActivityForConfigChanges(ActivityPluginBinding binding) {
        onAttachedToActivity(binding);
    }
    @Override
    public void onMethodCall(MethodCall call, Result result) {
        if (call.method.equals("enablePrivacyScreen")) {
            secure = true;
            applySecureFlag();
            result.success(null);
        }
        else if (call.method.equals("disablePrivacyScreen")) {
            secure = false;
            applySecureFlag();
            if (cover != null) cover.setVisibility(View.GONE);
            result.success(null);
        }
        // System UI the app asked for itself takes the focus too: the cover is
        // held back for it, whichever way iOS shows it.
        else if (call.method.equals("suspendPrivacyScreen")) {
            held += 1;
            result.success(null);
        }
        else if (call.method.equals("resumePrivacyScreen")) {
            held = Math.max(0, held - 1);
            result.success(null);
        }
        // The background of the lock screen, for the cover.
        else if (call.method.equals("setCoverColor")) {
            if (call.arguments instanceof Number) {
                coverColor = ((Number) call.arguments).intValue();
                if (cover != null) cover.setColor(coverColor);
            }
            result.success(null);
        }
        // Nothing to reveal: the surface is new on every return, so there is no
        // old frame to hold a cover over. Accepted so callers need no platform check.
        else if (call.method.equals("reveal")) {
            result.success(null);
        }
        else {
            result.notImplemented();
        }
    }
}
