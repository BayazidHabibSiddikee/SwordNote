package com.swordnote.swordnote

import android.net.Uri
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var pendingStep: ByteArray? = null
    private var pendingSaveResult: MethodChannel.Result? = null

    private val createStepDocument = registerForActivityResult(
        ActivityResultContracts.CreateDocument("model/step")
    ) { uri: Uri? ->
        val result = pendingSaveResult
        pendingSaveResult = null
        if (uri == null) {
            pendingStep = null
            result?.success(false)
            return@registerForActivityResult
        }
        try {
            val bytes = pendingStep ?: throw IllegalStateException("No STEP content")
            contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                ?: throw IllegalStateException("Could not open the selected file")
            result?.success(true)
        } catch (error: Exception) {
            result?.error("STEP_SAVE_FAILED", error.message, null)
        } finally {
            pendingStep = null
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "swordnote/files")
            .setMethodCallHandler { call, result ->
                if (call.method != "saveStep") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingSaveResult != null) {
                    result.error("SAVE_IN_PROGRESS", "A file save is already open", null)
                    return@setMethodCallHandler
                }
                val bytes = call.argument<ByteArray>("bytes")
                val requestedName = call.argument<String>("fileName") ?: "swordnote-model.step"
                if (bytes == null || bytes.isEmpty()) {
                    result.error("INVALID_STEP", "STEP content is empty", null)
                    return@setMethodCallHandler
                }
                pendingStep = bytes
                pendingSaveResult = result
                createStepDocument.launch(requestedName)
            }
    }
}
