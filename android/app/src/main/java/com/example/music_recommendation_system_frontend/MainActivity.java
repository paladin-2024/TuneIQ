package com.example.music_recommendation_system_frontend;

import android.Manifest;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.os.Build;
import android.os.Bundle;
import com.ryanheise.audioservice.AudioServiceActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends AudioServiceActivity {
    @Override
    protected void onCreate(Bundle state) {
        if (Build.VERSION.SDK_INT >= 26) {
            createPlayingChannel();
        }
        super.onCreate(state);
    }

    @Override
    public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        Widgets.connect(getApplicationContext(), engine);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "tuneiq/notifications")
                .setMethodCallHandler((call, result) -> {
                    // Android shows this at most twice, and never once it is allowed.
                    if (Build.VERSION.SDK_INT >= 33) {
                        requestPermissions(new String[] {Manifest.permission.POST_NOTIFICATIONS}, 1);
                    }
                    result.success(null);
                });
    }

    /**
     * audio_service would make a channel of low importance, which phones can hide on the lock screen as "silent". The
     * importance of a channel that exists cannot be raised, so this one has another name than the first.
     */
    @androidx.annotation.RequiresApi(26)
    private void createPlayingChannel() {
        var manager = getSystemService(NotificationManager.class);
        manager.deleteNotificationChannel("tuneiq.audio");
        var channel = new NotificationChannel("tuneiq.playing", "Now playing", NotificationManager.IMPORTANCE_DEFAULT);
        channel.setSound(null, null);
        channel.enableVibration(false);
        channel.setShowBadge(false);
        manager.createNotificationChannel(channel);
    }
}
