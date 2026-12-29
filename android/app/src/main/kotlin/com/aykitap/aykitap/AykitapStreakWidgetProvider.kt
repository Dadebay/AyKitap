package com.aykitap.aykitap

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.util.Log
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/** Profile-style weekly streak widget. Widget launchers do not run continuous
 * animations, so the flame uses a glow treatment and refreshes with real data. */
class AykitapStreakWidgetProvider : HomeWidgetProvider() {
  private companion object {
    const val TAG = "AykitapStreakWidget"
    val DAY_LABELS = arrayOf("M", "T", "W", "T", "F", "S", "S")
  }

  /** Text is drawn to bitmaps sized for the widget, so a resize needs a redraw. */
  override fun onAppWidgetOptionsChanged(
    context: Context,
    appWidgetManager: AppWidgetManager,
    appWidgetId: Int,
    newOptions: Bundle,
  ) = onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))

  override fun onUpdate(
    context: Context,
    appWidgetManager: AppWidgetManager,
    appWidgetIds: IntArray,
    widgetData: SharedPreferences,
  ) {
    val streak = widgetData.getInt("streak", 0)
    val bestStreak = widgetData.getInt("best_streak", 0)
    // The numbers may have been written yesterday or last week: the system
    // redraws this on its own (updatePeriodMillis), the app may not have run.
    val now = Calendar.getInstance()
    val saved = widgetData.getString("streak_date", null)?.let { text ->
      runCatching { SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(text) }.getOrNull()
    }?.let { date -> Calendar.getInstance().apply { time = date } } ?: now
    val sameDay = dayKey(saved) == dayKey(now)
    val sameWeek = mondayKey(saved) == mondayKey(now)
    val todayPages = if (sameDay) widgetData.getInt("today_pages", 0) else 0
    val todayWeekday = isoWeekday(now)
    val weekRead =
      if (sameWeek) widgetData.getString("week_read", null) ?: "0000000" else "0000000"

    appWidgetIds.forEach { id ->
      val options = appWidgetManager.getAppWidgetOptions(id)
      val widgetWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250).toFloat()
      val widgetHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 124)
      val titleMaxWidth = (widgetWidth - 140f).coerceAtLeast(100f)
      Log.i(
        TAG,
        "update id=$id size=${widgetWidth.toInt()}x$widgetHeight " +
          "titleMax=${titleMaxWidth.toInt()} bitmapFont=true",
      )
      val views = RemoteViews(context.packageName, R.layout.aykitap_streak_widget).apply {
        setGilroyText(
          context,
          R.id.streak_title,
          if (streak == 1) "1 day streak" else "$streak day streak",
          textSizeSp = 17f,
          color = Color.parseColor("#211D2B"),
          bold = true,
          maxWidthDp = titleMaxWidth,
        )
        setGilroyText(
          context,
          R.id.streak_best,
          "Best: $bestStreak days",
          textSizeSp = 10.5f,
          color = Color.parseColor("#746D7D"),
          maxWidthDp = titleMaxWidth,
        )
        setGilroyText(
          context,
          R.id.streak_today_pages_count,
          "$todayPages",
          textSizeSp = 18f,
          color = Color.parseColor("#D95F14"),
          bold = true,
          maxWidthDp = 42f,
        )
        setGilroyText(
          context,
          R.id.streak_pages_label,
          "PAGES",
          textSizeSp = 7.5f,
          color = Color.parseColor("#B4703F"),
          bold = true,
          maxWidthDp = 42f,
          letterSpacingEm = 0.12f,
        )
        bindWeek(context, weekRead, todayWeekday)

        val intent = Intent(
          Intent.ACTION_VIEW,
          Uri.parse("aykitap://streak"),
          context,
          AppActivity::class.java,
        )
        val pending = PendingIntent.getActivity(
          context,
          id + 10000,
          intent,
          PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        setOnClickPendingIntent(R.id.streak_widget_container, pending)
      }
      appWidgetManager.updateAppWidget(id, views)
    }
  }

  /** 1 (Monday) .. 7 (Sunday). */
  private fun isoWeekday(day: Calendar) = (day.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1

  private fun dayKey(day: Calendar) =
    day.get(Calendar.YEAR) * 1000 + day.get(Calendar.DAY_OF_YEAR)

  private fun mondayKey(day: Calendar) = dayKey(
    (day.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, 1 - isoWeekday(day)) },
  )

  private fun RemoteViews.bindWeek(context: Context, weekRead: String, todayWeekday: Int) {
    val circles = intArrayOf(
      R.id.streak_day_1_circle, R.id.streak_day_2_circle, R.id.streak_day_3_circle,
      R.id.streak_day_4_circle, R.id.streak_day_5_circle, R.id.streak_day_6_circle,
      R.id.streak_day_7_circle,
    )
    val labels = intArrayOf(
      R.id.streak_day_1_label, R.id.streak_day_2_label, R.id.streak_day_3_label,
      R.id.streak_day_4_label, R.id.streak_day_5_label, R.id.streak_day_6_label,
      R.id.streak_day_7_label,
    )
    circles.forEachIndexed { index, circleId ->
      val met = weekRead.getOrNull(index) == '1'
      val today = index + 1 == todayWeekday
      setTextViewText(circleId, if (met) "🔥" else if (today) "•" else "")
      // Render labels in-process; Android 16 drops resource Typefaces while
      // serializing RemoteViews for the launcher.
      setGilroyText(
        context,
        labels[index],
        DAY_LABELS[index],
        textSizeSp = 9f,
        color = Color.parseColor(if (today) "#8D4DFF" else "#8B8491"),
        bold = true,
        maxWidthDp = 18f,
      )
      setInt(
        circleId,
        "setBackgroundResource",
        when {
          met -> R.drawable.aykitap_widget_day_read
          today -> R.drawable.aykitap_widget_day_today
          else -> R.drawable.aykitap_widget_day_empty
        },
      )
      setTextColor(circleId, if (today) Color.parseColor("#8D4DFF") else Color.WHITE)
    }
  }
}
