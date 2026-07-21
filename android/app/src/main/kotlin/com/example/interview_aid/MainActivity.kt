package com.example.interview_aid

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var speechEventSink: EventChannel.EventSink? = null
    private var speechManager: SpeechRecognitionManager? = null
    private var voiceOutputManager: VoiceOutputManager? = null
    private var pendingStartAfterPermission = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        speechManager = SpeechRecognitionManager(
            this,
            object : SpeechRecognitionManager.Callback {
                override fun onReady() {
                    sendSpeechEvent("ready")
                }

                override fun onPartialResult(text: String) {
                    sendSpeechEvent("partial", text = text)
                }

                override fun onFinalResult(text: String) {
                    sendSpeechEvent("final", text = text)
                }

                override fun onError(message: String) {
                    sendSpeechEvent("error", message = message)
                }

                override fun onEnded() {
                    sendSpeechEvent("ended")
                }
            },
        )
        voiceOutputManager = VoiceOutputManager(this)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "interview_aid/native_speech",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isSpeechAvailable" -> result.success(speechManager?.isAvailable == true)
                "isListening" -> result.success(speechManager?.isListening == true)
                "startListening" -> {
                    startListeningWithPermission()
                    result.success(true)
                }
                "stopListening" -> {
                    speechManager?.stopListening()
                    result.success(true)
                }
                "cancelListening" -> {
                    speechManager?.cancelListening()
                    result.success(true)
                }
                "speak" -> {
                    val text = call.argument<String>("text").orEmpty()
                    voiceOutputManager?.speak(text)
                    result.success(true)
                }
                "stopSpeaking" -> {
                    voiceOutputManager?.stop()
                    result.success(true)
                }
                "isTtsReady" -> result.success(voiceOutputManager?.isReady == true)
                "setTtsEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    voiceOutputManager?.setEnabled(enabled)
                    result.success(voiceOutputManager?.isEnabled == true)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "interview_aid/speech_events",
        ).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    speechEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    speechEventSink = null
                }
            },
        )
    }

    private fun startListeningWithPermission() {
        if (hasRecordAudioPermission()) {
            speechManager?.startListening()
            return
        }
        pendingStartAfterPermission = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), RECORD_AUDIO_REQUEST_CODE)
        }
    }

    private fun hasRecordAudioPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != RECORD_AUDIO_REQUEST_CODE || !pendingStartAfterPermission) {
            return
        }
        pendingStartAfterPermission = false
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted) {
            speechManager?.startListening()
        } else {
            sendSpeechEvent("error", message = "请开启麦克风权限后再开始识别")
            sendSpeechEvent("ended")
        }
    }

    private fun sendSpeechEvent(type: String, text: String = "", message: String = "") {
        mainHandler.post {
            speechEventSink?.success(
                mapOf(
                    "type" to type,
                    "text" to text,
                    "message" to message,
                ),
            )
        }
    }

    override fun onDestroy() {
        speechManager?.destroy()
        speechManager = null
        voiceOutputManager?.close()
        voiceOutputManager = null
        super.onDestroy()
    }

    private companion object {
        const val RECORD_AUDIO_REQUEST_CODE = 7301
    }
}
