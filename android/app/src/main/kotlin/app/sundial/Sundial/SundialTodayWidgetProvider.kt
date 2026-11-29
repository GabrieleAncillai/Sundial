package app.sundial.Sundial

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class SundialTodayWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { widgetId ->
            val next = widgetData.getString("sundial_widget_next", null) ?: ""
            val views = RemoteViews(context.packageName, R.layout.sundial_today_widget).apply {
                setTextViewText(
                    R.id.widget_title,
                    widgetData.getString("sundial_widget_title", null) ?: "Sundial",
                )
                setTextViewText(
                    R.id.widget_plan,
                    widgetData.getString("sundial_widget_plan", null) ?: "",
                )
                setTextViewText(R.id.widget_next, next)
                setViewVisibility(R.id.widget_next, if (next.isEmpty()) View.GONE else View.VISIBLE)
                setTextViewText(
                    R.id.widget_updated,
                    widgetData.getString("sundial_widget_updated", null) ?: "",
                )
                setOnClickPendingIntent(
                    R.id.widget_container,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
