package br.maraltinho.mascote_rotina.focus

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.provider.AlarmClock
import android.provider.Settings
import android.util.Log
import br.maraltinho.mascote_rotina.MainActivity
import br.maraltinho.mascote_rotina.R

/**
 * Serviço em primeiro plano que observa qual app está na frente e cobre com
 * [LockOverlayActivity] quando ele não está nas exceções e a meta ainda não
 * foi cumprida. Só roda dentro de uma sessão que o usuário iniciou.
 */
class FocusBlockerService : Service() {

    companion object {
        const val ACTION_START = "br.maraltinho.mascote_rotina.focus.START"
        const val ACTION_UPDATE = "br.maraltinho.mascote_rotina.focus.UPDATE"
        const val ACTION_EMERGENCY = "br.maraltinho.mascote_rotina.focus.EMERGENCY"
        const val ACTION_STOP = "br.maraltinho.mascote_rotina.focus.STOP"

        private const val CHANNEL_ID = "focus"
        private const val NOTIFICATION_ID = 41
        private const val POLL_MS = 800L
        private const val TAG = "FocusBlocker"

        fun startIntent(context: Context, goalPages: Int, remaining: Int): Intent =
            Intent(context, FocusBlockerService::class.java).apply {
                action = ACTION_START
                putExtra("goal", goalPages)
                putExtra("remaining", remaining)
            }

        fun stopIntent(context: Context): Intent =
            Intent(context, FocusBlockerService::class.java).apply {
                action = ACTION_STOP
            }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var lastOverlayAt = 0L
    private var lastBlockedPackage: String? = null

    private val poll = object : Runnable {
        override fun run() {
            if (!FocusState.running) return
            tick()
            if (FocusState.running) handler.postDelayed(this, POLL_MS)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        FocusState.load(this)
        FocusState.fixedAllowed = resolveFixedAllowed()
        createChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                val goal = (intent.getIntExtra("goal", 20)).coerceIn(1, 9999)
                val remaining = (intent.getIntExtra("remaining", goal))
                    .coerceIn(0, 9999)
                FocusState.goalPages = goal
                FocusState.remaining = remaining
                FocusState.running = true
                FocusState.resetDayIfNeeded()
                FocusState.save(this)
                startForegroundCompat()
                handler.removeCallbacks(poll)
                handler.postDelayed(poll, POLL_MS)
            }

            ACTION_UPDATE -> {
                if (!FocusState.running) return START_NOT_STICKY
                FocusState.remaining = (intent.getIntExtra("remaining", 0))
                    .coerceIn(0, 9999)
                FocusState.save(this)
                if (FocusState.remaining <= 0) {
                    stopFocus("goal")
                } else {
                    updateNotification()
                }
            }

            ACTION_EMERGENCY -> {
                val ok = FocusState.grantEmergency(
                    this,
                    intent.getIntExtra("minutes", FocusState.EMERGENCY_MINUTES),
                )
                if (ok) {
                    FocusState.overlayVisible = false
                    updateNotification()
                }
            }

            ACTION_STOP -> stopFocus("manual")

            else -> {
                if (FocusState.running) {
                    startForegroundCompat()
                    handler.removeCallbacks(poll)
                    handler.postDelayed(poll, POLL_MS)
                } else {
                    stopSelf()
                }
            }
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(poll)
        super.onDestroy()
    }

    // ------------------------------------------------------------- observação

    private fun tick() {
        if (!FocusState.running) return
        if (FocusState.remaining <= 0) {
            stopFocus("goal")
            return
        }

        val power = getSystemService(PowerManager::class.java)
        if (power == null || !power.isInteractive) return
        if (FocusState.overlayVisible) return

        val now = System.currentTimeMillis()
        if (now < FocusState.emergencyUntil) return

        val pkg = foregroundPackage() ?: return
        if (FocusState.isAllowed(pkg)) {
            lastBlockedPackage = null
            return
        }

        // Evita relançar o overlay em loop quando o app bloqueado insiste.
        if (pkg == lastBlockedPackage && now - lastOverlayAt < 1_500L) return
        lastBlockedPackage = pkg
        lastOverlayAt = now
        launchOverlay(pkg)
    }

    private fun foregroundPackage(): String? {
        if (!hasUsageAccess()) return null
        val usage = getSystemService(UsageStatsManager::class.java) ?: return null
        val now = System.currentTimeMillis()
        val events = try {
            usage.queryEvents(now - 10_000L, now)
        } catch (error: Exception) {
            return null
        } ?: return null

        var lastPackage: String? = null
        var lastTime = 0L
        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            @Suppress("DEPRECATION")
            if (event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND &&
                event.timeStamp >= lastTime
            ) {
                lastPackage = event.packageName
                lastTime = event.timeStamp
            }
        }
        return lastPackage
    }

    private fun launchOverlay(pkg: String) {
        FocusState.overlayVisible = true
        val intent = Intent(this, LockOverlayActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
            putExtra("blocked", pkg)
        }
        try {
            startActivity(intent)
        } catch (error: Exception) {
            FocusState.overlayVisible = false
            Log.w(TAG, "não foi possível abrir o overlay", error)
        }
    }

    private fun hasUsageAccess(): Boolean {
        return try {
            val ops = getSystemService(android.app.AppOpsManager::class.java)
                ?: return false
            val mode = if (Build.VERSION.SDK_INT >= 29) {
                ops.unsafeCheckOpNoThrow(
                    android.app.AppOpsManager.OPSTR_GET_USAGE_STATS,
                    android.os.Process.myUid(),
                    packageName,
                )
            } else {
                @Suppress("DEPRECATION")
                ops.checkOpNoThrow(
                    android.app.AppOpsManager.OPSTR_GET_USAGE_STATS,
                    android.os.Process.myUid(),
                    packageName,
                )
            }
            mode == android.app.AppOpsManager.MODE_ALLOWED
        } catch (error: Exception) {
            false
        }
    }

    // -------------------------------------------------------------- exceções

    private fun resolveFixedAllowed(): Set<String> {
        val fixed = mutableSetOf<String>()
        fixed.add(packageName)
        fixed.add("com.android.systemui")
        fixed.add("com.android.settings")

        fun addResolved(intent: Intent) {
            try {
                val info = packageManager.resolveActivity(
                    intent,
                    PackageManager.MATCH_DEFAULT_ONLY,
                )
                info?.activityInfo?.packageName?.let { fixed.add(it) }
            } catch (_: Exception) {
                // Sem resolvedor: segue com o que já está na lista.
            }
        }

        addResolved(
            Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME),
        )
        addResolved(Intent(Intent.ACTION_DIAL))
        addResolved(
            Intent(
                Intent.ACTION_SENDTO,
                Uri.parse("smsto:"),
            ),
        )
        addResolved(Intent(AlarmClock.ACTION_SHOW_ALARMS))
        addResolved(Intent(Settings.ACTION_SETTINGS))
        return fixed
    }

    // -------------------------------------------------------------- sessão

    private fun stopFocus(reason: String) {
        FocusState.running = false
        FocusState.overlayVisible = false
        FocusState.emergencyUntil = 0L
        FocusState.save(this)
        handler.removeCallbacks(poll)
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (_: Exception) {
            // Serviço já sem notificação.
        }
        stopSelf()
    }

    // --------------------------------------------------------- notificação

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Modo foco",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Sessão de leitura que libera os apps ao cumprir a meta."
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun buildNotification(): Notification {
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val stop = PendingIntent.getService(
            this,
            1,
            stopIntent(this),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val remaining = FocusState.remaining.coerceAtLeast(0)
        val text = if (remaining == 0) {
            "Meta cumprida. Apps liberados."
        } else {
            "$remaining páginas para liberar os apps."
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("Modo foco")
            .setContentText(text)
            .setSmallIcon(R.drawable.ic_focus)
            .setContentIntent(open)
            .setOngoing(true)
            .setShowWhen(false)
            .addAction(
                Notification.Action.Builder(
                    R.drawable.ic_focus,
                    "Encerrar sessão",
                    stop,
                ).build(),
            )
            .build()
    }

    private fun startForegroundCompat() {
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun updateNotification() {
        if (!FocusState.running) return
        try {
            val manager = getSystemService(NotificationManager::class.java)
            manager?.notify(NOTIFICATION_ID, buildNotification())
        } catch (_: Exception) {
            // Notificação é conveniência; o bloqueio continua.
        }
    }
}
