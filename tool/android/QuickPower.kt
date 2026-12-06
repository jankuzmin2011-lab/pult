package PACKAGE_NAME

// Кнопка питания без приложения: плитка в шторке и виджет на рабочем столе.
// Коды питания последнего открытого устройства приложение кладёт сюда (quickSet),
// а эти классы шлют их через ИК-передатчик сами — даже когда приложение закрыто.

import android.annotation.TargetApi
import android.app.Activity
import android.app.PendingIntent
import android.app.StatusBarManager
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.hardware.ConsumerIrManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.widget.RemoteViews
import java.util.concurrent.Executors

object QuickPower {
    private const val PREFS = "pult_quick"
    private val exec = Executors.newSingleThreadExecutor()

    fun save(ctx: Context, name: String, kind: String, codes: List<*>) {
        val parts = ArrayList<String>()
        for (c in codes) {
            val m = c as? Map<*, *> ?: continue
            val f = (m["freq"] as? Number)?.toInt() ?: continue
            val list = m["pattern"] as? List<*> ?: continue
            val p = list.mapNotNull { (it as? Number)?.toInt() }
            if (p.isNotEmpty()) parts.add("$f:" + p.joinToString(","))
        }
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("name", name)
            .putString("kind", kind)
            .putString("codes", parts.joinToString(";"))
            .apply()
        refresh(ctx)
    }

    fun name(ctx: Context): String? =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("name", null)

    private fun codes(ctx: Context): List<Pair<Int, IntArray>> {
        val raw = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("codes", null) ?: return emptyList()
        val out = ArrayList<Pair<Int, IntArray>>()
        for (part in raw.split(";")) {
            val i = part.indexOf(':')
            if (i <= 0) continue
            val f = part.substring(0, i).toIntOrNull() ?: continue
            val p = part.substring(i + 1).split(",").mapNotNull { it.toIntOrNull() }.toIntArray()
            if (p.isNotEmpty()) out.add(Pair(f, p))
        }
        return out
    }

    /** Послать «Питание». false — нечего слать или в телефоне нет ИК. */
    fun fire(ctx: Context): Boolean {
        val list = codes(ctx)
        if (list.isEmpty()) return false
        val ir = ctx.getSystemService(Context.CONSUMER_IR_SERVICE) as? ConsumerIrManager ?: return false
        if (!ir.hasIrEmitter()) return false
        exec.execute {
            for (c in list) {
                try {
                    ir.transmit(c.first, c.second)
                } catch (e: Exception) {
                }
                try {
                    Thread.sleep(120)
                } catch (e: Exception) {
                }
            }
        }
        return true
    }

    fun refresh(ctx: Context) {
        try {
            val mgr = AppWidgetManager.getInstance(ctx)
            val ids = mgr.getAppWidgetIds(ComponentName(ctx, PowerWidget::class.java))
            for (id in ids) mgr.updateAppWidget(id, PowerWidget.views(ctx))
        } catch (e: Exception) {
        }
        if (Build.VERSION.SDK_INT >= 24) {
            try {
                TileService.requestListeningState(ctx, ComponentName(ctx, PowerTile::class.java))
            } catch (e: Exception) {
            }
        }
    }

    /** Android 13+: системное окно «Добавить плитку в шторку?». */
    fun requestTile(activity: Activity): Boolean {
        if (Build.VERSION.SDK_INT < 33) return false
        return try {
            val sbm = activity.getSystemService(StatusBarManager::class.java) ?: return false
            sbm.requestAddTileService(
                ComponentName(activity, PowerTile::class.java),
                "Пульт",
                Icon.createWithResource(activity, R.drawable.pult_tile),
                activity.mainExecutor
            ) { }
            true
        } catch (e: Exception) {
            false
        }
    }

    /** Окно рабочего стола «Добавить виджет?». */
    fun requestWidget(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT < 26) return false
        return try {
            val mgr = AppWidgetManager.getInstance(ctx)
            if (!mgr.isRequestPinAppWidgetSupported) return false
            mgr.requestPinAppWidget(ComponentName(ctx, PowerWidget::class.java), null, null)
        } catch (e: Exception) {
            false
        }
    }
}

@TargetApi(24)
class PowerTile : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        update(false)
    }

    private fun update(active: Boolean) {
        val t = qsTile ?: return
        val n = QuickPower.name(this)
        t.label = n ?: "Пульт"
        if (Build.VERSION.SDK_INT >= 29) t.subtitle = if (n == null) "откройте устройство" else "питание"
        t.state = when {
            n == null -> Tile.STATE_UNAVAILABLE
            active -> Tile.STATE_ACTIVE
            else -> Tile.STATE_INACTIVE
        }
        t.updateTile()
    }

    override fun onClick() {
        super.onClick()
        if (QuickPower.fire(this)) {
            update(true)
            Handler(Looper.getMainLooper()).postDelayed({
                try {
                    update(false)
                } catch (e: Exception) {
                }
            }, 900)
        }
    }
}

class PowerWidget : AppWidgetProvider() {
    companion object {
        const val ACTION = "pult.action.POWER"

        fun views(ctx: Context): RemoteViews {
            val v = RemoteViews(ctx.packageName, R.layout.pult_widget)
            v.setTextViewText(R.id.pult_widget_name, QuickPower.name(ctx) ?: "Пульт")
            val i = Intent(ctx, PowerWidget::class.java).setAction(ACTION)
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
            v.setOnClickPendingIntent(R.id.pult_widget_root, PendingIntent.getBroadcast(ctx, 7, i, flags))
            return v
        }
    }

    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        for (id in ids) mgr.updateAppWidget(id, views(ctx))
    }

    override fun onReceive(ctx: Context, intent: Intent) {
        super.onReceive(ctx, intent)
        if (intent.action == ACTION) QuickPower.fire(ctx)
    }
}
