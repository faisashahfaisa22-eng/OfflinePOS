package com.qamvio.qamvio_pos

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        if (Build.VERSION.SDK_INT < 26) return
        val messenger = engine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "com.qamvio.qamvio_pos/kdf", StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()).setMethodCallHandler { call, result ->
            if (call.method != "derive") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                val chars = requireNotNull(call.argument<String>("password")).toCharArray()
                val salt = requireNotNull(call.argument<ByteArray>("salt"))
                val rounds = requireNotNull(call.argument<Int>("iterations"))
                val spec = PBEKeySpec(chars, salt, rounds, 256)
                chars.fill('\u0000')
                try {
                    val factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
                    result.success(factory.generateSecret(spec).encoded)
                } finally {
                    spec.clearPassword()
                }
            } catch (_: Exception) {
                result.error("unavailable", "Native provider unavailable", null)
            }
        }
    }
}
