package br.maraltinho.mascote_rotina.focus

import android.content.Context
import android.content.SharedPreferences
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Estado do modo foco compartilhado entre o serviço, o overlay e o canal do
 * Flutter. Tudo vive no mesmo processo; o SharedPreferences cobre o caso de
 * o processo do serviço sobreviver ao Flutter (ou o contrário).
 */
object FocusState {
    const val PREFS = "focus"
    const val MAX_EMERGENCY_PER_DAY = 2
    const val EMERGENCY_MINUTES = 5

    @Volatile var running = false
    @Volatile var goalPages = 20
    @Volatile var remaining = 20
    @Volatile var emergencyUntil = 0L
    @Volatile var overlayVisible = false
    @Volatile var emergencyUsedToday = 0
    @Volatile var emergencyDay = ""
    @Volatile var allowed: Set<String> = emptySet()
    @Volatile var fixedAllowed: Set<String> = emptySet()

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun load(context: Context) {
        val p = prefs(context)
        running = p.getBoolean("running", false)
        goalPages = p.getInt("goal", 20).coerceIn(1, 9999)
        remaining = p.getInt("remaining", goalPages).coerceIn(0, 9999)
        emergencyUntil = p.getLong("emergency_until", 0L)
        emergencyUsedToday = p.getInt("emergency_count", 0).coerceIn(0, 99)
        emergencyDay = p.getString("emergency_day", "") ?: ""
        allowed = p.getStringSet("allowed", emptySet())?.toSet() ?: emptySet()
    }

    fun save(context: Context) {
        prefs(context).edit()
            .putBoolean("running", running)
            .putInt("goal", goalPages)
            .putInt("remaining", remaining)
            .putLong("emergency_until", emergencyUntil)
            .putInt("emergency_count", emergencyUsedToday)
            .putString("emergency_day", emergencyDay)
            .putStringSet("allowed", allowed)
            .apply()
    }

    fun resetDayIfNeeded() {
        val today = dayKey()
        if (emergencyDay != today) {
            emergencyDay = today
            emergencyUsedToday = 0
            emergencyUntil = 0L
        }
    }

    fun dayKey(): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    /** Apps que nunca são bloqueados: o próprio app, sistema e exceções. */
    fun isAllowed(pkg: String?): Boolean {
        if (pkg.isNullOrBlank()) return true
        return pkg == "br.maraltinho.mascote_rotina" ||
            pkg in allowed ||
            pkg in fixedAllowed ||
            pkg == "android" ||
            pkg == "com.android.systemui" ||
            pkg.startsWith("com.android.permissioncontroller") ||
            pkg.startsWith("com.google.android.permissioncontroller") ||
            pkg.startsWith("com.android.launcher") ||
            pkg.startsWith("com.google.android.apps.nexuslauncher")
    }

    fun grantEmergency(context: Context, minutes: Int): Boolean {
        resetDayIfNeeded()
        if (emergencyUsedToday >= MAX_EMERGENCY_PER_DAY) return false
        emergencyUsedToday += 1
        val safeMinutes = minutes.coerceIn(1, 10)
        emergencyUntil = System.currentTimeMillis() + safeMinutes * 60_000L
        save(context)
        return true
    }

    fun clearSession(context: Context) {
        running = false
        remaining = 0
        emergencyUntil = 0L
        overlayVisible = false
        save(context)
    }
}
