package br.maraltinho.mascote_rotina

import android.Manifest
import android.app.AppOpsManager
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.Process
import android.os.StatFs
import android.provider.Settings
import android.view.WindowManager
import br.maraltinho.mascote_rotina.backup.BackupBridge
import br.maraltinho.mascote_rotina.focus.FocusBlockerService
import br.maraltinho.mascote_rotina.focus.FocusState
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var pendingNotificationResult: MethodChannel.Result? = null
    private lateinit var backup: BackupBridge

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "mascote/storage",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "freeBytes" -> {
                    try {
                        val stat = StatFs(filesDir.absolutePath)
                        result.success(stat.availableBytes)
                    } catch (error: Exception) {
                        result.error("storage", error.message, null)
                    }
                }

                "setKeepScreenOn" -> {
                    val enabled = call.arguments as? Boolean ?: false
                    if (enabled) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }

        backup = BackupBridge(this)
        backup.attach(
            MethodChannel(
                flutterEngine.dartExecutor.binaryMessenger,
                BackupBridge.CHANNEL,
            ),
        )

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "mascote/focus",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> startFocus(call, result)
                "stop" -> {
                    startService(FocusBlockerService.stopIntent(this))
                    result.success(true)
                }

                "updateRemaining" -> {
                    if (!FocusState.running) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val remaining = (call.argument<Int>("remaining") ?: 0)
                        .coerceIn(0, 9999)
                    startService(
                        Intent(this, FocusBlockerService::class.java).apply {
                            action = FocusBlockerService.ACTION_UPDATE
                            putExtra("remaining", remaining)
                        },
                    )
                    result.success(true)
                }

                "status" -> result.success(statusMap())
                "permissions" -> result.success(permissionsMap())
                "installedApps" -> result.success(installedApps())
                "setAllowed" -> {
                    val packages = sanitizePackages(
                        call.argument<List<String>>("packages") ?: emptyList(),
                    )
                    FocusState.allowed = packages.toSet()
                    FocusState.save(this)
                    result.success(packages.size)
                }

                "grantEmergency" -> {
                    val minutes = (call.argument<Int>("minutes") ?: 5)
                        .coerceIn(1, 10)
                    result.success(FocusState.grantEmergency(this, minutes))
                }

                "openUsageAccess" -> {
                    result.success(
                        openSettings(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)),
                    )
                }

                "openOverlaySettings" -> {
                    result.success(
                        openSettings(
                            Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName"),
                            ),
                        ),
                    )
                }

                "openNotificationSettings" -> {
                    result.success(
                        openSettings(
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(
                                    Settings.EXTRA_APP_PACKAGE,
                                    packageName,
                                ),
                        ),
                    )
                }

                "openBatterySettings" -> {
                    result.success(
                        openSettings(
                            Intent(
                                Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS,
                            ),
                        ),
                    )
                }

                "requestNotifications" -> requestNotifications(result)
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        if (::backup.isInitialized) backup.cancelPending()
        super.onDestroy()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (::backup.isInitialized &&
            backup.onActivityResult(requestCode, resultCode, data)
        ) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    // ---------------------------------------------------------------- foco

    private fun startFocus(call: MethodCall, result: MethodChannel.Result) {
        val goal = (call.argument<Int>("goalPages") ?: 0).coerceIn(1, 9999)
        val remaining = (call.argument<Int>("remaining") ?: goal)
            .coerceIn(0, 9999)
        if (!hasUsageAccess()) {
            result.error(
                "usage_access",
                "Conceda o acesso ao uso dos apps para o foco funcionar.",
                null,
            )
            return
        }
        if (!Settings.canDrawOverlays(this)) {
            result.error(
                "overlay",
                "Permita sobrepor outros apps para a tela de bloqueio aparecer.",
                null,
            )
            return
        }
        val allowed = sanitizePackages(
            call.argument<List<String>>("allowed") ?: emptyList(),
        )

        FocusState.load(this)
        FocusState.allowed = allowed.toSet()
        FocusState.goalPages = goal
        FocusState.remaining = remaining
        FocusState.running = true
        FocusState.overlayVisible = false
        FocusState.emergencyUntil = 0L
        FocusState.resetDayIfNeeded()
        FocusState.save(this)

        val intent = FocusBlockerService.startIntent(this, goal, remaining)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
        result.success(true)
    }

    private fun statusMap(): Map<String, Any?> = mapOf(
        "running" to FocusState.running,
        "goalPages" to FocusState.goalPages,
        "remaining" to FocusState.remaining,
        "emergencyUntil" to FocusState.emergencyUntil,
        "emergencyUsedToday" to FocusState.emergencyUsedToday,
        "emergencyLeftToday" to
            (FocusState.MAX_EMERGENCY_PER_DAY - FocusState.emergencyUsedToday)
                .coerceAtLeast(0),
        "overlayVisible" to FocusState.overlayVisible,
    )

    private fun permissionsMap(): Map<String, Boolean> = mapOf(
        "usageAccess" to hasUsageAccess(),
        "overlay" to Settings.canDrawOverlays(this),
        "notifications" to notificationsEnabled(),
        "batteryUnrestricted" to batteryUnrestricted(),
    )

    private fun installedApps(): List<Map<String, String>> {
        val launcher = Intent(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
        val seen = mutableSetOf<String>()
        val apps = mutableListOf<Map<String, String>>()
        try {
            val infos = packageManager.queryIntentActivities(launcher, 0)
            for (info in infos) {
                val pkg = info.activityInfo?.packageName ?: continue
                if (pkg == packageName || !seen.add(pkg)) continue
                val label = try {
                    info.loadLabel(packageManager).toString()
                } catch (_: Exception) {
                    pkg
                }
                apps.add(mapOf("package" to pkg, "label" to label))
            }
        } catch (_: Exception) {
            // Sem visibilidade de apps: lista vazia e o usuário usa só as fixas.
        }
        apps.sortBy { it["label"]?.lowercase() ?: "" }
        return apps
    }

    private fun sanitizePackages(input: List<String>): List<String> {
        val pattern = Regex("^[A-Za-z0-9_]+(\\.[A-Za-z0-9_]+)+$")
        return input
            .asSequence()
            .map { it.trim() }
            .filter { it.length in 3..200 && pattern.matches(it) }
            .distinct()
            .take(300)
            .toList()
    }

    private fun hasUsageAccess(): Boolean = try {
        val ops = getSystemService(AppOpsManager::class.java) ?: return false
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ops.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName,
            )
        } else {
            @Suppress("DEPRECATION")
            ops.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName,
            )
        }
        mode == AppOpsManager.MODE_ALLOWED
    } catch (_: Exception) {
        false
    }

    private fun notificationsEnabled(): Boolean = try {
        val manager = getSystemService(NotificationManager::class.java)
        manager?.areNotificationsEnabled() ?: false
    } catch (_: Exception) {
        false
    }

    private fun batteryUnrestricted(): Boolean = try {
        val power = getSystemService(PowerManager::class.java)
        power?.isIgnoringBatteryOptimizations(packageName) ?: false
    } catch (_: Exception) {
        false
    }

    private fun openSettings(intent: Intent): Boolean = try {
        startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (_: Exception) {
        false
    }

    private fun requestNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        if (notificationsEnabled()) {
            result.success(true)
            return
        }
        pendingNotificationResult = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_NOTIFICATIONS,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_NOTIFICATIONS) return
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingNotificationResult?.success(granted)
        pendingNotificationResult = null
    }

    companion object {
        private const val REQUEST_NOTIFICATIONS = 1001
    }
}
