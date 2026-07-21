package com.example.interview_aid;

import android.content.Context;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.util.Log;

import com.iflytek.sparkchain.core.SparkChain;
import com.iflytek.sparkchain.core.SparkChainConfig;
import com.iflytek.sparkchain.core.asr.ASR;
import com.iflytek.sparkchain.core.asr.AsrCallbacks;
import com.iflytek.sparkchain.core.asr.AudioAttributes;

import java.io.File;
import java.util.Arrays;
import java.util.concurrent.atomic.AtomicBoolean;

public class SpeechRecognitionManager {
    public interface Callback {
        void onReady();

        void onPartialResult(String text);

        void onFinalResult(String text);

        void onError(String message);

        void onEnded();
    }

    private static final String TAG = "InterviewAidASR";
    private static final int SAMPLE_RATE = 16000;
    private static final int SDK_ALREADY_INITIALIZED = 18303;
    private static final Object SDK_LOCK = new Object();
    private static boolean sparkChainInitialized = false;

    private final Context context;
    private final Callback callback;
    private final AtomicBoolean listening = new AtomicBoolean(false);
    private final AtomicBoolean shouldWriteAudio = new AtomicBoolean(false);
    private final AtomicBoolean writeErrorReported = new AtomicBoolean(false);

    private ASR asr;
    private PcmRecorder recorder;
    private int sessionId = 0;
    private volatile String latestText = "";

    public SpeechRecognitionManager(Context context, Callback callback) {
        this.context = context.getApplicationContext();
        this.callback = callback;
    }

    public boolean isAvailable() {
        return hasSdkCredentials();
    }

    public boolean isListening() {
        return listening.get();
    }

    public void startListening() {
        if (!hasSdkCredentials()) {
            callback.onError("讯飞语音识别配置缺失，请检查 android/local.properties");
            callback.onEnded();
            return;
        }

        if (listening.get()) {
            cancelListening();
        }

        if (!ensureSdkInitialized()) {
            callback.onEnded();
            return;
        }

        ensureAsr();
        latestText = "";
        writeErrorReported.set(false);

        int ret = asr.start(createAudioAttributes(), "interview-aid-" + (++sessionId));
        if (ret != 0) {
            callback.onError("讯飞语音识别启动失败，错误码：" + ret);
            callback.onEnded();
            return;
        }

        listening.set(true);
        shouldWriteAudio.set(true);
        recorder = new PcmRecorder(this::writeAudio);
        if (!recorder.start()) {
            shouldWriteAudio.set(false);
            listening.set(false);
            asr.stop(true);
            callback.onError("麦克风录音启动失败，请确认录音权限已开启");
            callback.onEnded();
            return;
        }
        callback.onReady();
    }

    public void stopListening() {
        if (!listening.get()) {
            return;
        }
        shouldWriteAudio.set(false);
        stopRecorder();
        listening.set(false);
        if (asr != null) {
            int ret = asr.stop(false);
            if (ret != 0) {
                callback.onError("讯飞语音识别停止失败，错误码：" + ret);
                callback.onEnded();
            }
        }
    }

    public void cancelListening() {
        shouldWriteAudio.set(false);
        stopRecorder();
        boolean wasListening = listening.getAndSet(false);
        if (asr != null && wasListening) {
            asr.stop(true);
        }
        callback.onEnded();
    }

    public void destroy() {
        cancelListening();
        asr = null;
        synchronized (SDK_LOCK) {
            if (sparkChainInitialized) {
                SparkChain.getInst().unInit();
                sparkChainInitialized = false;
            }
        }
    }

    private boolean ensureSdkInitialized() {
        synchronized (SDK_LOCK) {
            if (sparkChainInitialized) {
                return true;
            }
            File workDir = new File(context.getFilesDir(), "xfyun_sparkchain");
            if (!workDir.exists() && !workDir.mkdirs()) {
                callback.onError("讯飞 SDK 工作目录创建失败：" + workDir.getAbsolutePath());
                return false;
            }
            SparkChainConfig config = SparkChainConfig.builder()
                    .appID(BuildConfig.XFYUN_APP_ID)
                    .apiKey(BuildConfig.XFYUN_API_KEY)
                    .apiSecret(BuildConfig.XFYUN_API_SECRET)
                    .workDir(workDir.getAbsolutePath())
                    .logLevel(100);
            int ret = SparkChain.getInst().init(context, config);
            if (ret == 0 || ret == SDK_ALREADY_INITIALIZED) {
                sparkChainInitialized = true;
                return true;
            }
            callback.onError("讯飞 SDK 初始化失败，错误码：" + ret);
            return false;
        }
    }

    private void ensureAsr() {
        if (asr != null) {
            return;
        }
        asr = new ASR(
                BuildConfig.XFYUN_ASR_LANGUAGE,
                BuildConfig.XFYUN_ASR_DOMAIN,
                BuildConfig.XFYUN_ASR_ACCENT
        );
        if ("zh_cn".equals(BuildConfig.XFYUN_ASR_LANGUAGE)) {
            asr.dwa("wpgs");
        }
        asr.registerCallbacks(new AsrCallbacks() {
            @Override
            public void onResult(ASR.ASRResult result, Object userContext) {
                handleResult(result);
            }

            @Override
            public void onError(ASR.ASRError error, Object userContext) {
                handleError(error);
            }

            @Override
            public void onBeginOfSpeech() {
                callback.onReady();
            }

            @Override
            public void onEndOfSpeech() {
            }
        });
    }

    private AudioAttributes createAudioAttributes() {
        AudioAttributes attributes = new AudioAttributes();
        attributes.setSampleRate(SAMPLE_RATE);
        attributes.setEncoding("raw");
        attributes.setChannels(1);
        attributes.setBitdepth(16);
        return attributes;
    }

    private void writeAudio(byte[] audio, int size) {
        if (!shouldWriteAudio.get() || asr == null || size <= 0) {
            return;
        }
        byte[] chunk = Arrays.copyOf(audio, size);
        int ret = asr.write(chunk);
        if (ret != 0 && writeErrorReported.compareAndSet(false, true)) {
            shouldWriteAudio.set(false);
            Log.w(TAG, "ASR write failed: " + ret);
            callback.onError("讯飞语音数据写入失败，错误码：" + ret);
        }
    }

    private void handleResult(ASR.ASRResult result) {
        if (result == null) {
            return;
        }
        String text = safeText(result.getBestMatchText());
        int status = result.getStatus();
        if (!text.isEmpty()) {
            latestText = text;
        }
        if (status == 2) {
            shouldWriteAudio.set(false);
            stopRecorder();
            listening.set(false);
            callback.onFinalResult(latestText);
            callback.onEnded();
        } else if (!text.isEmpty()) {
            callback.onPartialResult(text);
        }
    }

    private void handleError(ASR.ASRError error) {
        shouldWriteAudio.set(false);
        stopRecorder();
        listening.set(false);
        if (error == null) {
            callback.onError("讯飞语音识别失败");
        } else {
            callback.onError("讯飞语音识别失败：" + error.getCode() + "，" + error.getErrMsg());
        }
        callback.onEnded();
    }

    private void stopRecorder() {
        PcmRecorder current = recorder;
        recorder = null;
        if (current != null) {
            current.stop();
        }
    }

    private boolean hasSdkCredentials() {
        return hasRealCredential(BuildConfig.XFYUN_APP_ID)
                && hasRealCredential(BuildConfig.XFYUN_API_KEY)
                && hasRealCredential(BuildConfig.XFYUN_API_SECRET);
    }

    private boolean hasRealCredential(String value) {
        return !isBlank(value) && !looksLikePlaceholder(value);
    }

    private boolean looksLikePlaceholder(String value) {
        String trimmed = value == null ? "" : value.trim();
        if (trimmed.startsWith("<") && trimmed.endsWith(">")) {
            return true;
        }
        return trimmed.contains("private-xfyun")
                || trimmed.contains("your-xfyun")
                || trimmed.contains("replace-me");
    }

    private boolean isBlank(String value) {
        return value == null || value.trim().isEmpty();
    }

    private String safeText(String text) {
        return text == null ? "" : text.trim();
    }

    private interface AudioChunkCallback {
        void onAudioChunk(byte[] data, int size);
    }

    private static class PcmRecorder {
        private final AudioChunkCallback callback;
        private final AtomicBoolean recording = new AtomicBoolean(false);
        private AudioRecord audioRecord;
        private Thread thread;

        PcmRecorder(AudioChunkCallback callback) {
            this.callback = callback;
        }

        boolean start() {
            int minBuffer = AudioRecord.getMinBufferSize(
                    SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT
            );
            int bufferSize = Math.max(minBuffer, 1280);
            try {
                audioRecord = new AudioRecord(
                        MediaRecorder.AudioSource.MIC,
                        SAMPLE_RATE,
                        AudioFormat.CHANNEL_IN_MONO,
                        AudioFormat.ENCODING_PCM_16BIT,
                        bufferSize
                );
                if (audioRecord.getState() != AudioRecord.STATE_INITIALIZED) {
                    release();
                    return false;
                }
                recording.set(true);
                thread = new Thread(() -> recordLoop(bufferSize), "interview-aid-asr-recorder");
                thread.start();
                return true;
            } catch (SecurityException | IllegalArgumentException e) {
                Log.e(TAG, "AudioRecord start failed", e);
                release();
                return false;
            }
        }

        void stop() {
            recording.set(false);
            Thread currentThread = thread;
            if (currentThread != null && currentThread != Thread.currentThread()) {
                try {
                    currentThread.join(500L);
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                }
            }
            release();
        }

        private void recordLoop(int bufferSize) {
            android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_URGENT_AUDIO);
            byte[] buffer = new byte[bufferSize];
            try {
                audioRecord.startRecording();
                while (recording.get()) {
                    int read = audioRecord.read(buffer, 0, buffer.length);
                    if (read > 0) {
                        callback.onAudioChunk(buffer, read);
                    }
                }
            } catch (IllegalStateException e) {
                Log.e(TAG, "AudioRecord loop failed", e);
            } finally {
                release();
            }
        }

        private synchronized void release() {
            AudioRecord record = audioRecord;
            audioRecord = null;
            if (record == null) {
                return;
            }
            try {
                if (record.getRecordingState() == AudioRecord.RECORDSTATE_RECORDING) {
                    record.stop();
                }
            } catch (IllegalStateException ignored) {
            }
            record.release();
        }
    }
}
