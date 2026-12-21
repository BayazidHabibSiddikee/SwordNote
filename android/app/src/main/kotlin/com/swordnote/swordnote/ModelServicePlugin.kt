package com.swordnote.swordnote

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class ModelServicePlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private val modelService = ModelService()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "com.swordnote.swordnote/model_service")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        if (ModelService.isAvailable) modelService.release()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "loadModel" -> {
                val path = call.argument<String>("modelPath")
                if (path == null) {
                    result.error("invalid_path", "modelPath is required", null)
                    return
                }
                try {
                    result.success(modelService.initModel(path, 2048, 4, 512) == 0)
                } catch (error: UnsatisfiedLinkError) {
                    result.error("native_unavailable", error.message, null)
                }
            }
            "isLoaded" -> result.success(modelService.isLoaded())
            "releaseModel" -> {
                if (ModelService.isAvailable) modelService.release()
                result.success(null)
            }
            "analyzeImage" -> result.error(
                "unsupported_model",
                "The bundled text model does not support image recognition.",
                null,
            )
            else -> result.notImplemented()
        }
    }
}

private class ModelService {
    external fun initModel(path: String, contextSize: Int, threads: Int, batchSize: Int): Int
    external fun isLoaded(): Boolean
    external fun release()

    companion object {
        var isAvailable: Boolean = false
            private set

        init {
            try {
                System.loadLibrary("swordnote_jni")
                isAvailable = true
            } catch (_: UnsatisfiedLinkError) {
                // The native library is optional when llama.cpp is not present.
            }
        }
    }
}
