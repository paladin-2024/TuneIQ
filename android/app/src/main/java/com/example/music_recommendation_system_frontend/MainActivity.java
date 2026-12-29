package com.example.music_recommendation_system_frontend;

import com.ryanheise.audioservice.AudioServiceActivity;
import io.flutter.embedding.engine.FlutterEngine;

public class MainActivity extends AudioServiceActivity {
    @Override
    public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        Widgets.connect(getApplicationContext(), engine);
    }
}
