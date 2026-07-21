package com.example.interview_aid;

import android.content.Context;
import android.media.MediaPlayer;
import android.os.Bundle;
import android.speech.tts.TextToSpeech;
import android.speech.tts.Voice;
import android.util.Log;

import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.Locale;
import java.util.Set;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicInteger;

public class VoiceOutputManager implements TextToSpeech.OnInitListener, AutoCloseable {
    private static final String TAG = "InterviewAidTTS";
    private static final String SHERPA_TTS_ENGINE_PACKAGE = "com.k2fsa.sherpa.onnx.tts.engine";
    private static final int REMOTE_TTS_CONNECT_TIMEOUT_MS = 5000;
    private static final int REMOTE_TTS_READ_TIMEOUT_MS = 30000;

    private final Context context;
    private final ExecutorService remoteTtsExecutor = Executors.newSingleThreadExecutor();
    private final Object playbackLock = new Object();
    private final AtomicInteger speechGeneration = new AtomicInteger();
    private TextToSpeech textToSpeech;
    private MediaPlayer remoteMediaPlayer;
    private File remoteAudioFile;
    private boolean usingPreferredEngine = true;
    private volatile boolean ready = false;
    private volatile boolean enabled = true;
    private Locale activeLocale = Locale.TAIWAN;

    public VoiceOutputManager(Context context) {
        this.context = context.getApplicationContext();
        this.textToSpeech = new TextToSpeech(this.context, this, SHERPA_TTS_ENGINE_PACKAGE);
    }

    @Override
    public void onInit(int status) {
        if (status != TextToSpeech.SUCCESS || textToSpeech == null) {
            Log.w(TAG, "TextToSpeech init failed, status=" + status);
            ready = false;
            if (usingPreferredEngine) {
                retryWithSystemEngine();
            }
            return;
        }
        configurePreferredVoice();
    }

    public boolean isReady() {
        return isRemoteTtsConfigured() || (ready && textToSpeech != null);
    }

    public boolean isEnabled() {
        return enabled;
    }

    public void setEnabled(boolean enabled) {
        this.enabled = enabled;
        if (!enabled) {
            stop();
        }
    }

    public void speak(String text) {
        if (!enabled) {
            return;
        }
        String trimmed = text.trim();
        if (trimmed.isEmpty()) {
            return;
        }

        if (isRemoteTtsConfigured()) {
            speakRemote(trimmed);
            return;
        }

        speakLocal(trimmed);
    }

    private void speakLocal(String trimmed) {
        if (textToSpeech == null || !ready) {
            Log.w(TAG, "TextToSpeech is not ready, dropping utterance");
            return;
        }
        Bundle params = new Bundle();
        String utteranceId = "interview-aid-tts-" + System.currentTimeMillis();
        int result = textToSpeech.speak(trimmed, TextToSpeech.QUEUE_FLUSH, params, utteranceId);
        if (result == TextToSpeech.ERROR) {
            Log.w(TAG, "TextToSpeech failed to speak");
        }
    }

    private void speakRemote(String text) {
        int generation = speechGeneration.incrementAndGet();
        stopRemotePlayback();
        remoteTtsExecutor.execute(() -> {
            File audioFile = null;
            try {
                audioFile = requestRemoteTts(text);
                if (generation != speechGeneration.get()) {
                    deleteQuietly(audioFile);
                    return;
                }
                playRemoteAudio(audioFile, generation);
            } catch (Exception e) {
                Log.w(TAG, "Remote TTS failed, falling back to local TTS", e);
                deleteQuietly(audioFile);
                speakLocal(text);
            }
        });
    }

    private File requestRemoteTts(String text) throws Exception {
        JSONObject payload = new JSONObject()
                .put("text", text)
                .put("language", BuildConfig.REMOTE_TTS_LANGUAGE)
                .put("voice", BuildConfig.REMOTE_TTS_VOICE);
        byte[] body = payload.toString().getBytes(StandardCharsets.UTF_8);

        HttpURLConnection connection = (HttpURLConnection) new URL(BuildConfig.REMOTE_TTS_URL).openConnection();
        connection.setRequestMethod("POST");
        connection.setConnectTimeout(REMOTE_TTS_CONNECT_TIMEOUT_MS);
        connection.setReadTimeout(REMOTE_TTS_READ_TIMEOUT_MS);
        connection.setDoOutput(true);
        connection.setRequestProperty("Content-Type", "application/json; charset=utf-8");
        connection.setRequestProperty("Accept", "audio/mpeg");
        try (OutputStream output = connection.getOutputStream()) {
            output.write(body);
        }

        int status = connection.getResponseCode();
        if (status < 200 || status >= 300) {
            String error = readErrorBody(connection);
            connection.disconnect();
            throw new IllegalStateException("Remote TTS HTTP " + status + ": " + error);
        }

        File audioFile = File.createTempFile("interview-aid-remote-tts-", ".mp3", context.getCacheDir());
        try (InputStream input = connection.getInputStream();
             FileOutputStream output = new FileOutputStream(audioFile, false)) {
            byte[] buffer = new byte[8192];
            int read;
            while ((read = input.read(buffer)) >= 0) {
                output.write(buffer, 0, read);
            }
        } finally {
            connection.disconnect();
        }
        if (audioFile.length() <= 0) {
            deleteQuietly(audioFile);
            throw new IllegalStateException("远端 TTS 返回了空音频");
        }
        return audioFile;
    }

    private void playRemoteAudio(File audioFile, int generation) throws Exception {
        MediaPlayer player = new MediaPlayer();
        player.setDataSource(audioFile.getAbsolutePath());
        player.setOnCompletionListener(mp -> {
            synchronized (playbackLock) {
                if (remoteMediaPlayer == mp) {
                    remoteMediaPlayer = null;
                    deleteQuietly(remoteAudioFile);
                    remoteAudioFile = null;
                }
            }
            mp.release();
        });
        player.setOnErrorListener((mp, what, extra) -> {
            Log.w(TAG, "Remote TTS playback failed, what=" + what + ", extra=" + extra);
            synchronized (playbackLock) {
                if (remoteMediaPlayer == mp) {
                    remoteMediaPlayer = null;
                    deleteQuietly(remoteAudioFile);
                    remoteAudioFile = null;
                }
            }
            mp.release();
            return true;
        });
        player.prepare();
        synchronized (playbackLock) {
            if (generation != speechGeneration.get()) {
                player.release();
                deleteQuietly(audioFile);
                return;
            }
            stopRemotePlaybackLocked();
            remoteMediaPlayer = player;
            remoteAudioFile = audioFile;
            player.start();
        }
    }

    private String readErrorBody(HttpURLConnection connection) {
        InputStream input = connection.getErrorStream();
        if (input == null) {
            return "";
        }
        try (InputStream stream = input) {
            byte[] buffer = new byte[1024];
            int read = stream.read(buffer);
            if (read <= 0) {
                return "";
            }
            return new String(buffer, 0, read, StandardCharsets.UTF_8);
        } catch (Exception ignored) {
            return "";
        }
    }

    private boolean isRemoteTtsConfigured() {
        return BuildConfig.REMOTE_TTS_URL != null
                && !BuildConfig.REMOTE_TTS_URL.trim().isEmpty()
                && BuildConfig.REMOTE_TTS_VOICE != null
                && !BuildConfig.REMOTE_TTS_VOICE.trim().isEmpty();
    }

    public void stop() {
        speechGeneration.incrementAndGet();
        stopRemotePlayback();
        if (textToSpeech != null) {
            textToSpeech.stop();
        }
    }

    @Override
    public void close() {
        TextToSpeech tts = textToSpeech;
        textToSpeech = null;
        ready = false;
        speechGeneration.incrementAndGet();
        stopRemotePlayback();
        remoteTtsExecutor.shutdownNow();
        if (tts != null) {
            tts.stop();
            tts.shutdown();
        }
    }

    private void stopRemotePlayback() {
        synchronized (playbackLock) {
            stopRemotePlaybackLocked();
        }
    }

    private void stopRemotePlaybackLocked() {
        MediaPlayer player = remoteMediaPlayer;
        File audioFile = remoteAudioFile;
        remoteMediaPlayer = null;
        remoteAudioFile = null;
        if (player != null) {
            try {
                player.stop();
            } catch (Exception ignored) {
            }
            player.release();
        }
        deleteQuietly(audioFile);
    }

    private void deleteQuietly(File file) {
        if (file != null && file.exists() && !file.delete()) {
            Log.d(TAG, "Unable to delete temp TTS file: " + file.getAbsolutePath());
        }
    }

    private void configurePreferredVoice() {
        if (textToSpeech == null) {
            return;
        }

        Locale locale = Locale.TAIWAN;
        int support = textToSpeech.setLanguage(locale);
        if (support == TextToSpeech.LANG_MISSING_DATA || support == TextToSpeech.LANG_NOT_SUPPORTED) {
            locale = Locale.SIMPLIFIED_CHINESE;
            support = textToSpeech.setLanguage(locale);
        }

        if (support == TextToSpeech.LANG_MISSING_DATA || support == TextToSpeech.LANG_NOT_SUPPORTED) {
            Log.w(TAG, "No supported Chinese TextToSpeech locale found");
            ready = false;
            return;
        }

        activeLocale = locale;
        Voice voice = findPreferredVoice(textToSpeech.getVoices(), locale);
        if (voice != null) {
            textToSpeech.setVoice(voice);
            Log.d(TAG, "Selected TTS voice=" + voice.getName() + ", locale=" + voice.getLocale());
        } else {
            Log.d(TAG, "Using default TTS voice for locale=" + activeLocale);
        }
        textToSpeech.setSpeechRate(1.0f);
        textToSpeech.setPitch(1.0f);
        ready = true;
    }

    private void retryWithSystemEngine() {
        TextToSpeech failedTts = textToSpeech;
        textToSpeech = null;
        usingPreferredEngine = false;
        if (failedTts != null) {
            failedTts.shutdown();
        }
        Log.w(TAG, "Falling back to system TextToSpeech engine");
        textToSpeech = new TextToSpeech(context, this);
    }

    private Voice findPreferredVoice(Set<Voice> voices, Locale preferredLocale) {
        if (voices == null || voices.isEmpty()) {
            return null;
        }

        Voice bestVoice = null;
        int bestScore = Integer.MIN_VALUE;
        for (Voice voice : voices) {
            if (voice == null || voice.getLocale() == null) {
                continue;
            }
            int score = scoreVoice(voice, preferredLocale);
            if (score > bestScore) {
                bestScore = score;
                bestVoice = voice;
            }
        }
        return bestScore > 0 ? bestVoice : null;
    }

    private int scoreVoice(Voice voice, Locale preferredLocale) {
        Locale locale = voice.getLocale();
        int score = 0;
        if (sameLocale(locale, preferredLocale)) {
            score += 100;
        } else if ("zh".equalsIgnoreCase(locale.getLanguage())
                && "TW".equalsIgnoreCase(locale.getCountry())) {
            score += 95;
        } else if ("zh".equalsIgnoreCase(locale.getLanguage())) {
            score += 50;
        } else {
            return 0;
        }

        String name = voice.getName() == null ? "" : voice.getName().toLowerCase(Locale.US);
        if (name.contains("zh-tw") || name.contains("taiwan") || name.contains("tw")) {
            score += 20;
        }
        if (name.contains("female") || name.contains("woman") || name.contains("girl")) {
            score += 12;
        }
        if (voice.isNetworkConnectionRequired()) {
            score -= 25;
        }
        score += voice.getQuality();
        score -= voice.getLatency();
        return score;
    }

    private boolean sameLocale(Locale a, Locale b) {
        return a != null
                && b != null
                && a.getLanguage().equalsIgnoreCase(b.getLanguage())
                && a.getCountry().equalsIgnoreCase(b.getCountry());
    }
}
