package com.example.interview_aid

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.database.Cursor
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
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
    private var pendingResumePickResult: MethodChannel.Result? = null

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
                "loadInterviewProfile" -> result.success(loadInterviewProfile())
                "saveInterviewProfile" -> {
                    saveInterviewProfile(call.arguments)
                    result.success(true)
                }
                "pickResume" -> pickResume(result)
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

    private fun loadInterviewProfile(): Map<String, Any?> {
        val preferences = getSharedPreferences(PROFILE_PREFERENCES, MODE_PRIVATE)
        return mapOf(
            "candidateName" to preferences.getString("candidateName", ""),
            "targetPosition" to preferences.getString("targetPosition", ""),
            "selfIntro" to preferences.getString("selfIntro", ""),
            "difficulty" to preferences.getString("difficulty", "普通"),
            "durationMinutes" to preferences.getInt("durationMinutes", 30),
            "resumeName" to preferences.getString("resumeName", ""),
            "resumeUri" to preferences.getString("resumeUri", ""),
        )
    }

    private fun saveInterviewProfile(arguments: Any?) {
        val profile = arguments as? Map<*, *> ?: emptyMap<String, Any?>()
        val preferences = getSharedPreferences(PROFILE_PREFERENCES, MODE_PRIVATE)
        preferences.edit()
            .putString("candidateName", profile["candidateName"]?.toString().orEmpty())
            .putString("targetPosition", profile["targetPosition"]?.toString().orEmpty())
            .putString("selfIntro", profile["selfIntro"]?.toString().orEmpty())
            .putString("difficulty", profile["difficulty"]?.toString() ?: "普通")
            .putInt("durationMinutes", profile["durationMinutes"].toIntOrDefault(30))
            .putString("resumeName", profile["resumeName"]?.toString().orEmpty())
            .putString("resumeUri", profile["resumeUri"]?.toString().orEmpty())
            .apply()
    }

    private fun pickResume(result: MethodChannel.Result) {
        if (pendingResumePickResult != null) {
            result.error("resume_picker_busy", "正在选择简历，请稍候", null)
            return
        }

        pendingResumePickResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf(
                    "application/pdf",
                    "application/msword",
                    "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                    "text/plain",
                    "text/markdown",
                ),
            )
        }
        try {
            startActivityForResult(intent, RESUME_PICK_REQUEST_CODE)
        } catch (error: Exception) {
            pendingResumePickResult = null
            result.error("resume_picker_unavailable", "当前设备无法打开文件选择器", error.message)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != RESUME_PICK_REQUEST_CODE) {
            return
        }

        val result = pendingResumePickResult ?: return
        pendingResumePickResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }

        persistReadableUri(uri, data?.flags ?: 0)
        result.success(
            mapOf(
                "name" to resolveDisplayName(uri),
                "uri" to uri.toString(),
            ),
        )
    }

    private fun persistReadableUri(uri: Uri, flags: Int) {
        val takeFlags = flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
        if (takeFlags == 0) {
            return
        }
        try {
            contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (_: SecurityException) {
        }
    }

    private fun resolveDisplayName(uri: Uri): String {
        var cursor: Cursor? = null
        return try {
            cursor = contentResolver.query(uri, null, null, null, null)
            if (cursor != null && cursor.moveToFirst()) {
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index >= 0) {
                    cursor.getString(index).orEmpty()
                } else {
                    uri.lastPathSegment.orEmpty()
                }
            } else {
                uri.lastPathSegment.orEmpty()
            }
        } finally {
            cursor?.close()
        }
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
        const val RESUME_PICK_REQUEST_CODE = 7302
        const val PROFILE_PREFERENCES = "interview_profile"
    }
}

private fun Any?.toIntOrDefault(defaultValue: Int): Int {
    return when (this) {
        is Int -> this
        is Number -> toInt()
        is String -> toIntOrNull() ?: defaultValue
        else -> defaultValue
    }
}
