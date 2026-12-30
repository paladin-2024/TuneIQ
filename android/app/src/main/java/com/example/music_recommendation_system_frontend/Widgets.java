package com.example.music_recommendation_system_frontend;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Build;
import android.widget.RemoteViews;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;
import java.io.IOException;
import java.net.URL;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONException;
import org.json.JSONObject;

/** What the home screen widgets show. The app sends it when it changes, and it stays for when the app is closed. */
final class Widgets {
    static final String PLAYING = "playing";
    static final String BET = "bet";

    private static final int COVER_SIZE = 320;
    private static final ExecutorService THREAD = Executors.newSingleThreadExecutor();

    /** Null while the app does not run, also when Android only starts it for a widget. */
    private static MethodChannel app;

    /** The last cover of each widget, by its address. */
    private static final Map<String, Bitmap> COVERS = new ConcurrentHashMap<>();

    interface Drawing {
        RemoteViews draw(Context context, JSONObject content, Bitmap cover);
    }

    private Widgets() {
    }

    static void connect(Context context, FlutterEngine engine) {
        app = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "tuneiq/widgets");
        app.setMethodCallHandler((call, result) -> {
            if (call.method.equals("add")) {
                var manager = AppWidgetManager.getInstance(context);
                result.success(Build.VERSION.SDK_INT >= 26 && manager.isRequestPinAppWidgetSupported()
                        && manager.requestPinAppWidget(name(context, call.arguments()), null, null));
                return;
            }
            var content = call.arguments == null ? "{}" : new JSONObject((Map<?, ?>) call.arguments).toString();
            kept(context).edit().putString(call.method, content).apply();
            refresh(context, call.method, null);
            result.success(null);
        });
        engine.addEngineLifecycleListener(new FlutterEngine.EngineLifecycleListener() {
            @Override
            public void onPreEngineRestart() {
            }

            @Override
            public void onEngineWillDestroy() {
                app = null;
                refresh(context, PLAYING, null);
            }
        });
    }

    static boolean appRuns() {
        return app != null;
    }

    static void toggle(Context context) {
        if (app == null) {
            refresh(context, PLAYING, null);
        } else {
            app.invokeMethod("toggle", null);
        }
    }

    static PendingIntent open(Context context) {
        return PendingIntent.getActivity(context, 0, new Intent(context, MainActivity.class)
                .setAction(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE);
    }

    /** @param done runs at the end; may be null */
    static void refresh(Context context, String widget, Runnable done) {
        THREAD.execute(() -> {
            try {
                draw(context, widget);
            } finally {
                if (done != null) {
                    done.run();
                }
            }
        });
    }

    private static ComponentName name(Context context, String widget) {
        return new ComponentName(context, widget.equals(PLAYING) ? PlayingWidget.class : BetWidget.class);
    }

    private static void draw(Context context, String widget) {
        var manager = AppWidgetManager.getInstance(context);
        var name = name(context, widget);
        if (manager.getAppWidgetIds(name).length == 0) {
            return;
        }
        Drawing drawing = widget.equals(PLAYING) ? PlayingWidget::draw : BetWidget::draw;
        var content = content(context, widget);
        var address = content.optString("cover");
        var cover = COVERS.get(address);
        manager.updateAppWidget(name, drawing.draw(context, content, cover));
        if (cover == null && address.startsWith("https://")) {
            cover = load(address);
            if (cover != null) {
                COVERS.clear();
                COVERS.put(address, cover);
                manager.updateAppWidget(name, drawing.draw(context, content, cover));
            }
        }
    }

    private static JSONObject content(Context context, String widget) {
        try {
            return new JSONObject(kept(context).getString(widget, "{}"));
        } catch (JSONException e) {
            return new JSONObject();
        }
    }

    private static SharedPreferences kept(Context context) {
        return context.getSharedPreferences("widgets", Context.MODE_PRIVATE);
    }

    /** Small enough for Android's limit on what a widget may hold; null without a connection. */
    private static Bitmap load(String address) {
        try {
            var connection = new URL(address).openConnection();
            connection.setConnectTimeout(5000);
            connection.setReadTimeout(5000);
            try (var in = connection.getInputStream()) {
                var cover = BitmapFactory.decodeStream(in);
                return cover == null ? null : Bitmap.createScaledBitmap(cover, COVER_SIZE, COVER_SIZE, true);
            }
        } catch (IOException e) {
            return null;
        }
    }
}
