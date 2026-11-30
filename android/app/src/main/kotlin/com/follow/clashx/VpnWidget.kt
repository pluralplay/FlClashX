package com.follow.clashx

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews
import com.follow.clashx.common.QuickAction
import com.follow.clashx.common.quickIntent
import com.follow.clashx.common.toPendingIntent

/** A 1x1 home screen toggle: the logo in colour while the VPN runs, in grey otherwise. */
class VpnWidget : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        render(context, ServiceState.runState.value, appWidgetManager, appWidgetIds)
    }

    companion object {
        fun render(context: Context, runState: RunState) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, VpnWidget::class.java))
            if (ids.isNotEmpty()) render(context, runState, manager, ids)
        }

        // QuickActionActivity asks for the VPN permission when a start still needs it.
        private fun render(
            context: Context,
            runState: RunState,
            manager: AppWidgetManager,
            ids: IntArray,
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_vpn).apply {
                setImageViewResource(
                    R.id.widget_vpn_icon,
                    if (runState == RunState.STARTED) R.drawable.widget_vpn_on else R.drawable.widget_vpn_off,
                )
                setOnClickPendingIntent(R.id.widget_vpn_icon, QuickAction.TOGGLE.quickIntent.toPendingIntent)
            }
            manager.updateAppWidget(ids, views)
        }
    }
}
