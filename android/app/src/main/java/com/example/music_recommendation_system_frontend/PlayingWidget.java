package com.example.music_recommendation_system_frontend;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.widget.RemoteViews;
import org.json.JSONObject;

/** The song or episode that is on, with a play button. */
public class PlayingWidget extends AppWidgetProvider {
    private static final String TOGGLE = "tuneiq.TOGGLE";

    @Override
    public void onUpdate(Context context, AppWidgetManager manager, int[] ids) {
        Widgets.refresh(context.getApplicationContext(), Widgets.PLAYING, goAsync()::finish);
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        if (TOGGLE.equals(intent.getAction())) {
            Widgets.toggle(context.getApplicationContext());
        } else {
            super.onReceive(context, intent);
        }
    }

    static RemoteViews draw(Context context, JSONObject content, Bitmap cover) {
        var views = new RemoteViews(context.getPackageName(), R.layout.widget_playing);
        boolean empty = !content.has("title");
        boolean plays = Widgets.appRuns() && content.optBoolean("playing");
        views.setTextViewText(R.id.title,
                empty ? context.getString(R.string.widget_nothing) : content.optString("title"));
        views.setTextViewText(R.id.line, empty ? context.getString(R.string.widget_open) : content.optString("line"));
        views.setImageViewBitmap(R.id.cover, cover);
        views.setImageViewResource(R.id.play, plays ? R.drawable.widget_pause : R.drawable.widget_play);
        views.setContentDescription(R.id.play, context.getString(plays ? R.string.widget_pause : R.string.widget_play));
        views.setOnClickPendingIntent(android.R.id.background, Widgets.open(context));
        // A closed app has nothing to go on with, so the button opens it.
        views.setOnClickPendingIntent(R.id.play, empty || !Widgets.appRuns() ? Widgets.open(context)
                : PendingIntent.getBroadcast(context, 0, new Intent(context, PlayingWidget.class).setAction(TOGGLE),
                        PendingIntent.FLAG_IMMUTABLE));
        return views;
    }
}
