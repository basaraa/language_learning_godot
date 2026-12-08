package org.kotoba.speech;

import android.os.Handler;
import android.os.Looper;
import android.speech.tts.TextToSpeech;
import android.speech.tts.UtteranceProgressListener;
import android.speech.tts.Voice;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Locale;
import java.util.Set;

public final class KotobaSpeechPlugin extends GodotPlugin {
    private static final SignalInfo ERROR = new SignalInfo("speech_error", String.class);
    private final Handler ui = new Handler(Looper.getMainLooper());
    private TextToSpeech engine;
    private List<String> providers;
    private String pending = "";
    private String state = "idle";
    private String currentUtterance = "";
    private int attempt;

    public KotobaSpeechPlugin(Godot godot) {
        super(godot);
    }

    @Override public String getPluginName() { return "KotobaSpeech"; }

    @Override public Set<SignalInfo> getPluginSignals() {
        return Collections.singleton(ERROR);
    }

    @UsedByGodot
    public void speak(String text) {
        ui.post(() -> {
            pending = text;
            if (state.equals("ready") && offlineJapanese(engine.getVoice())) {
                playPending();
            } else if (!state.equals("loading")) {
                providers = null;
                connect(null);
            }
        });
    }

    @UsedByGodot
    public void stop() {
        ui.post(this::stopPlayback);
    }

    @Override public void onMainPause() {
        stopPlayback();
    }

    @Override public void onMainDestroy() {
        attempt++;
        ui.removeCallbacksAndMessages(null);
        shutdown();
    }

    private void connect(String provider) {
        state = "loading";
        shutdown();
        int token = ++attempt;
        // Post even if Android calls the listener inside the constructor.
        engine = new TextToSpeech(getContext().getApplicationContext(),
                result -> ui.post(() -> initialized(token, result)), provider);
        ui.postDelayed(() -> initialized(token, TextToSpeech.ERROR), 5000);
    }

    private void initialized(int token, int result) {
        if (token != attempt || !state.equals("loading")) {
            return;
        }
        if (providers == null) {
            providers = new ArrayList<>();
            String defaultProvider = engine.getDefaultEngine();
            for (TextToSpeech.EngineInfo provider : engine.getEngines()) {
                if (!provider.name.equals(defaultProvider) || result != TextToSpeech.SUCCESS) {
                    providers.add(provider.name);
                }
            }
        }
        if (result == TextToSpeech.SUCCESS && selectOfflineVoice()) {
            state = "ready";
            engine.setOnUtteranceProgressListener(new UtteranceProgressListener() {
                @Override public void onStart(String id) { }
                @Override public void onDone(String id) { }
                @Override public void onError(String id) {
                    ui.post(() -> {
                        if (currentUtterance.equals(id)) {
                            emitSignal(ERROR, "playback_failed");
                        }
                    });
                }
            });
            playPending();
        } else if (!providers.isEmpty()) {
            connect(providers.remove(0));
        } else {
            shutdown();
            state = "idle";
            if (!pending.isEmpty()) {
                pending = "";
                emitSignal(ERROR, "voice_missing");
            }
        }
    }

    private boolean selectOfflineVoice() {
        engine.setLanguage(Locale.JAPAN);
        if (offlineJapanese(engine.getVoice())) {
            return true;
        }
        Set<Voice> voices = engine.getVoices();
        if (voices != null) {
            for (Voice voice : voices) {
                if (offlineJapanese(voice) && engine.setVoice(voice) == TextToSpeech.SUCCESS) {
                    return true;
                }
            }
        }
        return false;
    }

    private static boolean offlineJapanese(Voice voice) {
        return voice != null && "ja".equals(voice.getLocale().getLanguage())
                && !voice.isNetworkConnectionRequired()
                && !voice.getFeatures().contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED);
    }

    private void playPending() {
        if (!pending.isEmpty()) {
            currentUtterance = "kotoba-" + System.nanoTime();
            int result = engine.speak(pending, TextToSpeech.QUEUE_FLUSH, null, currentUtterance);
            pending = "";
            if (result != TextToSpeech.SUCCESS) {
                currentUtterance = "";
                emitSignal(ERROR, "playback_failed");
            }
        }
    }

    private void stopPlayback() {
        pending = "";
        currentUtterance = "";
        if (engine != null) {
            engine.stop();
        }
    }

    private void shutdown() {
        if (engine != null) {
            engine.shutdown();
            engine = null;
        }
    }
}
