package com.example.music_recommendation_system_frontend;

import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.graphics.Bitmap;
import android.widget.RemoteViews;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import org.json.JSONObject;

/** The one song a day the app is surest of. */
public class BetWidget extends AppWidgetProvider {
    @Override
    public void onUpdate(Context context, AppWidgetManager manager, int[] ids) {
        Widgets.refresh(context.getApplicationContext(), Widgets.BET, goAsync()::finish);
    }

    static RemoteViews draw(Context context, JSONObject content, Bitmap cover) {
        var views = new RemoteViews(context.getPackageName(), R.layout.widget_bet);
        boolean today = new SimpleDateFormat("yyyy-MM-dd", Locale.ROOT).format(new Date())
                .equals(content.optString("day"));
        // The app makes the bet when it opens, so until then there is only yesterday's.
        views.setTextViewText(R.id.title,
                today ? content.optString("title") : context.getString(R.string.widget_new_bet));
        views.setTextViewText(R.id.line, today ? content.optString("line") : context.getString(R.string.widget_open));
        views.setImageViewBitmap(R.id.cover, today ? cover : null);
        views.setOnClickPendingIntent(android.R.id.background, Widgets.open(context));
        return views;
    }
}
