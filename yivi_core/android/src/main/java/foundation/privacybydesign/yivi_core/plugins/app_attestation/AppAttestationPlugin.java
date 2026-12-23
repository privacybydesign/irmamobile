package foundation.privacybydesign.yivi_core.plugins.app_attestation;

import android.os.Handler;
import android.os.Looper;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;

import androidx.annotation.NonNull;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.KeyPairGenerator;
import java.security.KeyStore;
import java.security.MessageDigest;
import java.security.cert.Certificate;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * Proves to a backend that a request comes from this app on a real device, with
 * hardware key attestation: the secure hardware signs a certificate for a fresh
 * key, which states the data it was made for, which app asked for it and whether
 * the device runs a locked, verified system. Uses only the Android Keystore, so
 * the F-Droid app has it too.
 */
public class AppAttestationPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    private static final String KEYSTORE = "AndroidKeyStore";
    // One alias is enough: the executor attests one at a time, and the key is
    // deleted once its certificates are read.
    private static final String KEY_ALIAS = "app_attestation";

    private MethodChannel channel;
    private ExecutorService executor;
    private final Handler mainThread = new Handler(Looper.getMainLooper());

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        executor = Executors.newSingleThreadExecutor();
        channel = new MethodChannel(binding.getBinaryMessenger(), "yivi.app/app_attestation");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        channel = null;
        executor.shutdown();
        executor = null;
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        if (!call.method.equals("attest") || !(call.arguments instanceof String)) {
            result.notImplemented();
            return;
        }
        byte[] data = ((String) call.arguments).getBytes(StandardCharsets.UTF_8);
        // Making a key in the secure hardware can take a second.
        executor.execute(() -> {
            try {
                List<String> chain = attest(data);
                mainThread.post(() -> result.success(Collections.singletonMap("android_cert_chain", chain)));
            } catch (Exception e) {
                // Also what a device without hardware attestation ends up with.
                mainThread.post(() -> result.error("attestation_failed", e.toString(), null));
            }
        });
    }

    /** The certificate chain (base64 DER, leaf first) of a new key attested for SHA-256(data). */
    private static List<String> attest(byte[] data) throws GeneralSecurityException, IOException {
        KeyPairGenerator generator = KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, KEYSTORE);
        generator.initialize(new KeyGenParameterSpec.Builder(KEY_ALIAS, KeyProperties.PURPOSE_SIGN)
                .setDigests(KeyProperties.DIGEST_SHA256)
                .setAttestationChallenge(MessageDigest.getInstance("SHA-256").digest(data))
                .build());
        generator.generateKeyPair();

        KeyStore keyStore = KeyStore.getInstance(KEYSTORE);
        keyStore.load(null);
        try {
            List<String> chain = new ArrayList<>();
            for (Certificate certificate : keyStore.getCertificateChain(KEY_ALIAS)) {
                chain.add(Base64.encodeToString(certificate.getEncoded(), Base64.NO_WRAP));
            }
            return chain;
        } finally {
            keyStore.deleteEntry(KEY_ALIAS);
        }
    }
}
