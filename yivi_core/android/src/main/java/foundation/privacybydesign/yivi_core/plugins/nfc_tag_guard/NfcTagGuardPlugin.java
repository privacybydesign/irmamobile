package foundation.privacybydesign.yivi_core.plugins.nfc_tag_guard;

import android.app.Activity;
import android.app.Application;
import android.nfc.NfcAdapter;
import android.os.Bundle;
import android.util.Log;

import androidx.annotation.NonNull;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Set;
import java.util.WeakHashMap;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;

/**
 * Keeps an NFC tag that is near the phone away from Android's own tag handling,
 * so a document that stays on the phone after it was read does not make Android
 * sound, vibrate and show "No supported application for this NFC tag" over and
 * over.
 *
 * <p>From {@code ignoreTags} until {@code stopIgnoringTags}, the app's activity
 * in front is in reader mode with a callback that ignores the tag and without
 * platform sounds. Reader mode belongs to one activity and only works while that
 * activity is in front. Android sets it again when the activity comes back; this
 * plugin also sets it for any other activity of the app that comes to the front,
 * such as the face check's.
 *
 * <p>A read (flutter_nfc_kit's poll) sets reader mode of its own, which replaces
 * this one, and its finish turns reader mode off, this one included. The Dart side
 * ({@code NfcTagGuard}) stops ignoring tags before a read and asks again after a
 * finish.
 */
public class NfcTagGuardPlugin implements MethodCallHandler, FlutterPlugin, ActivityAware,
        Application.ActivityLifecycleCallbacks {
    private static final String TAG = "NfcTagGuard";

    private static final int READER_FLAGS = NfcAdapter.FLAG_READER_NFC_A
            | NfcAdapter.FLAG_READER_NFC_B
            | NfcAdapter.FLAG_READER_NFC_F
            | NfcAdapter.FLAG_READER_NFC_V
            | NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK
            | NfcAdapter.FLAG_READER_NO_PLATFORM_SOUNDS;

    private static final NfcAdapter.ReaderCallback IGNORE_TAG = tag -> { };

    private MethodChannel channel;
    private Activity flutterActivity;
    private Application application;
    private boolean ignoring = false;
    private boolean watchingActivities = false;

    // The activities this plugin put in reader mode. Weak, so a finished activity
    // is not kept alive by it.
    private final Set<Activity> inReaderMode = Collections.newSetFromMap(new WeakHashMap<>());

    @Override
    public void onAttachedToEngine(@NonNull FlutterPlugin.FlutterPluginBinding binding) {
        channel = new MethodChannel(binding.getBinaryMessenger(), "yivi.app/nfc_tag_guard");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPlugin.FlutterPluginBinding binding) {
        stopIgnoringTags();
        if (channel != null) {
            channel.setMethodCallHandler(null);
            channel = null;
        }
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
        flutterActivity = binding.getActivity();
        application = flutterActivity.getApplication();
        if (ignoring) {
            watchActivities(true);
            // A new activity has none of the reader mode of the one before it.
            ignoreTagsIn(flutterActivity);
        }
    }

    @Override
    public void onDetachedFromActivity() {
        flutterActivity = null;
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
        onAttachedToActivity(binding);
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        onDetachedFromActivity();
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull Result result) {
        switch (call.method) {
            case "ignoreTags":
                ignoreTags();
                result.success(null);
                break;
            case "stopIgnoringTags":
                stopIgnoringTags();
                result.success(null);
                break;
            default:
                result.notImplemented();
        }
    }

    private void ignoreTags() {
        ignoring = true;
        watchActivities(true);
        // Also when already ignoring: a read's finish may have turned it off.
        if (flutterActivity != null) ignoreTagsIn(flutterActivity);
    }

    private void stopIgnoringTags() {
        ignoring = false;
        watchActivities(false);
        for (Activity activity : new ArrayList<>(inReaderMode)) {
            if (activity.isDestroyed()) continue;
            NfcAdapter adapter = NfcAdapter.getDefaultAdapter(activity);
            if (adapter == null) continue;
            try {
                adapter.disableReaderMode(activity);
            } catch (RuntimeException e) {
                Log.w(TAG, "Cannot turn reader mode off", e);
            }
        }
        inReaderMode.clear();
    }

    private void watchActivities(boolean watch) {
        if (watch == watchingActivities || application == null) return;
        if (watch) {
            application.registerActivityLifecycleCallbacks(this);
        } else {
            application.unregisterActivityLifecycleCallbacks(this);
        }
        watchingActivities = watch;
    }

    private void ignoreTagsIn(Activity activity) {
        if (activity.isDestroyed()) return;
        NfcAdapter adapter = NfcAdapter.getDefaultAdapter(activity);
        if (adapter == null) return;
        try {
            adapter.enableReaderMode(activity, IGNORE_TAG, READER_FLAGS, null);
            inReaderMode.add(activity);
        } catch (RuntimeException e) {
            Log.w(TAG, "Cannot turn reader mode on", e);
        }
    }

    @Override
    public void onActivityResumed(@NonNull Activity activity) {
        if (ignoring) ignoreTagsIn(activity);
    }

    @Override
    public void onActivityDestroyed(@NonNull Activity activity) {
        inReaderMode.remove(activity);
    }

    @Override
    public void onActivityCreated(@NonNull Activity activity, Bundle savedInstanceState) { }

    @Override
    public void onActivityStarted(@NonNull Activity activity) { }

    @Override
    public void onActivityPaused(@NonNull Activity activity) { }

    @Override
    public void onActivityStopped(@NonNull Activity activity) { }

    @Override
    public void onActivitySaveInstanceState(@NonNull Activity activity, @NonNull Bundle outState) { }
}
