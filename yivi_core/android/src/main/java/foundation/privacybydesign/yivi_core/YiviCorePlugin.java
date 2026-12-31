package foundation.privacybydesign.yivi_core;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;

import androidx.annotation.NonNull;

import foundation.privacybydesign.yivi_core.irma_mobile_bridge.DigitalCredentialsHost;
import foundation.privacybydesign.yivi_core.irma_mobile_bridge.IrmaMobileBridge;
import foundation.privacybydesign.yivi_core.plugins.app_attestation.AppAttestationPlugin;
import foundation.privacybydesign.yivi_core.plugins.app_integrity.AppIntegrityPlugin;
import foundation.privacybydesign.yivi_core.plugins.device_security.DeviceSecurityPlugin;
import foundation.privacybydesign.yivi_core.plugins.iiab.IIABPlugin;
import foundation.privacybydesign.yivi_core.plugins.nfc_settings.NfcSettingsPlugin;
import foundation.privacybydesign.yivi_core.plugins.privacy_screen.PrivacyScreenPlugin;
import foundation.privacybydesign.yivi_core.plugins.root_detection.RootDetectionPlugin;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.PluginRegistry;
import irmagobridge.Irmagobridge;

public class YiviCorePlugin implements FlutterPlugin, ActivityAware, PluginRegistry.NewIntentListener {
    private IrmaMobileBridge bridge;
    private MethodChannel channel;
    private static final String CHANNEL_NAME = "irma.app/irma_mobile_bridge";
    private Activity activity;
    private Context applicationContext;
    private IIABPlugin webBrowser;
    private PrivacyScreenPlugin privacyScreenPlugin;
    private RootDetectionPlugin rootDetectionPlugin;
    private DeviceSecurityPlugin deviceSecurityPlugin;
    private AppIntegrityPlugin appIntegrityPlugin;
    private AppAttestationPlugin appAttestationPlugin;
    private NfcSettingsPlugin nfcSettingsPlugin;

    public YiviCorePlugin() {
        Irmagobridge.prestart();
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        cleanupActivity();
        webBrowser.onDetachedFromActivityForConfigChanges();
        privacyScreenPlugin.onDetachedFromActivityForConfigChanges();
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
        activity = binding.getActivity();
        binding.addOnNewIntentListener(this);
        maybeCreateBridge();

        webBrowser.onReattachedToActivityForConfigChanges(binding);
        privacyScreenPlugin.onReattachedToActivityForConfigChanges(binding);
    }

    @Override
    public boolean onNewIntent(@NonNull Intent intent) {
        if (bridge != null) {
            bridge.onNewIntent(intent);
        }
        return true;
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
        binding.addOnNewIntentListener(this);
        activity = binding.getActivity();
        maybeCreateBridge();

        webBrowser.onAttachedToActivity(binding);
        privacyScreenPlugin.onAttachedToActivity(binding);
    }

    @Override
    public void onDetachedFromActivity() {
        cleanupActivity();
        webBrowser.onDetachedFromActivity();
        privacyScreenPlugin.onDetachedFromActivity();
    }

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        channel = new MethodChannel(binding.getBinaryMessenger(), CHANNEL_NAME);
        applicationContext = binding.getApplicationContext();
        // Don't create the bridge yet; we don't have an Activity.
        // We'll create it in onAttachedToActivity().

        webBrowser = new IIABPlugin();
        webBrowser.onAttachedToEngine(binding);

        privacyScreenPlugin = new PrivacyScreenPlugin();
        privacyScreenPlugin.onAttachedToEngine(binding);

        rootDetectionPlugin = new RootDetectionPlugin();
        rootDetectionPlugin.onAttachedToEngine(binding);

        deviceSecurityPlugin = new DeviceSecurityPlugin();
        deviceSecurityPlugin.onAttachedToEngine(binding);

        appIntegrityPlugin = new AppIntegrityPlugin();
        appIntegrityPlugin.onAttachedToEngine(binding);

        appAttestationPlugin = new AppAttestationPlugin();
        appAttestationPlugin.onAttachedToEngine(binding);

        nfcSettingsPlugin = new NfcSettingsPlugin();
        nfcSettingsPlugin.onAttachedToEngine(binding);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        if (channel != null) {
            channel.setMethodCallHandler(null);
            channel = null;
        }
        applicationContext = null;

        webBrowser.onDetachedFromEngine(binding);
        privacyScreenPlugin.onDetachedFromEngine(binding);
        rootDetectionPlugin.onDetachedFromEngine(binding);
        deviceSecurityPlugin.onDetachedFromEngine(binding);
        appIntegrityPlugin.onDetachedFromEngine(binding);
        appAttestationPlugin.onDetachedFromEngine(binding);
        nfcSettingsPlugin.onDetachedFromEngine(binding);
    }

    private void cleanupActivity() {
        if (bridge != null) {
            bridge.stop();
            bridge = null;
        }
        activity = null;
    }

    private void maybeCreateBridge() {
        if (bridge == null && channel != null && activity != null && applicationContext != null) {
            Intent launchIntent = activity.getIntent();
            Uri data = shouldDropDeepLink(launchIntent) ? null : launchIntent.getData();
            bridge = new IrmaMobileBridge(applicationContext, activity, channel, data);
            // When the app was launched to fulfil a W3C Digital Credentials API
            // request, the launching Activity is the credential-provider host: it
            // holds the request to deliver to Dart and the Intent the platform
            // reads its answer from. Wire it up before the app-ready handshake.
            if (activity instanceof DigitalCredentialsHost) {
                DigitalCredentialsHost host = (DigitalCredentialsHost) activity;
                bridge.setDigitalCredentials(host.getDigitalCredentialsRequestJson(), host);
            }
            channel.setMethodCallHandler(bridge);
        }
    }

    /**
     * Decides whether the deep link carried by the launching intent must be ignored.
     *
     * <p>When the user relaunches the app from the recents list — or Android restores
     * the task after a process kill — the original launching intent is replayed with
     * {@link Intent#FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY} set. In that case the deep
     * link has already been consumed, so re-firing it would replay a stale session URL
     * as a brand new session (the bug fixed in #568). A genuine new deep link arrives
     * without this flag (via {@code onNewIntent}), so it is left untouched.
     *
     * <p>Pure function of the intent's flags; extracted so the regression can be unit
     * tested without an Activity lifecycle.
     */
    static boolean shouldDropDeepLink(Intent launchIntent) {
        return (launchIntent.getFlags() & Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0;
    }
}
