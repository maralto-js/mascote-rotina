package br.maraltinho.mascote_rotina.backup

import android.app.Activity
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.OpenableColumns
import br.maraltinho.mascote_rotina.MainActivity
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream

/**
 * Exporta e importa o banco SQLite pelo seletor de arquivos do sistema (SAF).
 *
 * O arquivo escolhido na importação é hostil até prova em contrário: só entra
 * depois de conferir cabeçalho, tamanho, `user_version` e `quick_check`, e
 * sempre por cima de uma cópia (`pre_import.db`) feita pelo Dart. Qualquer
 * falha deixa o banco atual intacto.
 */
class BackupBridge(private val activity: MainActivity) {

    private data class Pending(
        val result: MethodChannel.Result,
        val sourcePath: String?,
    )

    private var pending: Pending? = null

    fun attach(channel: MethodChannel) {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "info" -> result.success(info())
                    "export" -> startExport(call, result)
                    "pickImport" -> startImport(result)
                    "applyImport" -> applyImport(call, result)
                    "restorePreImport" -> restorePreImport(result)
                    else -> result.notImplemented()
                }
            } catch (error: BackupException) {
                result.error(error.code, error.message, null)
            } catch (error: Exception) {
                result.error("backup", error.message ?: "Falha no backup.", null)
            }
        }
    }

    /** Fecha uma operação pendente quando a activity morre (ex.: usuário saiu). */
    fun cancelPending() {
        val current = pending ?: return
        pending = null
        try {
            current.result.error("cancelled", "Operação cancelada.", null)
        } catch (_: Exception) {
            // Canal já desmontado.
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        val current = pending ?: return false
        when (requestCode) {
            REQ_EXPORT -> {
                pending = null
                if (resultCode != Activity.RESULT_OK || data?.data == null) {
                    current.result.success(false)
                    return true
                }
                val uri = data.data!!
                try {
                    copyToUri(File(current.sourcePath ?: ""), uri)
                    prefs().edit()
                        .putLong(KEY_LAST_EXPORT, System.currentTimeMillis())
                        .apply()
                    current.result.success(true)
                } catch (error: Exception) {
                    current.result.error(
                        "export",
                        "Não foi possível salvar o backup.",
                        null,
                    )
                }
                return true
            }

            REQ_IMPORT -> {
                pending = null
                if (resultCode != Activity.RESULT_OK || data?.data == null) {
                    current.result.success(null)
                    return true
                }
                try {
                    current.result.success(importFromUri(data.data!!))
                } catch (error: BackupException) {
                    current.result.error(error.code, error.message, null)
                } catch (error: Exception) {
                    current.result.error(
                        "import",
                        "Não foi possível ler esse arquivo.",
                        null,
                    )
                }
                return true
            }
        }
        return false
    }

    // ------------------------------------------------------------- exportar

    private fun startExport(call: MethodCall, result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy", "Já existe um backup em andamento.", null)
            return
        }
        val sourcePath = call.argument<String>("sourcePath")
        val suggested = sanitizeFileName(call.argument<String>("suggestedName"))
        val source = sourcePath?.let { File(it) }
        if (source == null || !source.isFile || source.length() <= 0) {
            result.error("source", "Arquivo de backup não encontrado.", null)
            return
        }
        pending = Pending(result, source.path)
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/octet-stream"
            putExtra(Intent.EXTRA_TITLE, suggested)
        }
        try {
            activity.startActivityForResult(intent, REQ_EXPORT)
        } catch (error: Exception) {
            pending = null
            result.error("picker", "Não há app para salvar arquivos.", null)
        }
    }

    private fun copyToUri(source: File, uri: Uri) {
        val resolver = activity.contentResolver
        val output = resolver.openOutputStream(uri, "wt")
            ?: throw IOException("destino indisponível")
        output.use { out ->
            source.inputStream().use { input ->
                input.copyTo(out, BUFFER_SIZE)
            }
        }
    }

    // -------------------------------------------------------------- importar

    private fun startImport(result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy", "Já existe um backup em andamento.", null)
            return
        }
        pending = Pending(result, null)
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf(
                    "application/octet-stream",
                    "application/x-sqlite3",
                    "application/vnd.sqlite3",
                ),
            )
        }
        try {
            activity.startActivityForResult(intent, REQ_IMPORT)
        } catch (error: Exception) {
            pending = null
            result.error("picker", "Não há app para abrir arquivos.", null)
        }
    }

    private fun importFromUri(uri: Uri): Map<String, Any?> {
        val pendingFile = File(activity.filesDir, PENDING_DB)
        try {
            val input = activity.contentResolver.openInputStream(uri)
                ?: throw BackupException("import", "Arquivo não encontrado.")
            val size = copyWithLimit(input, pendingFile)
            val version = validate(pendingFile)
            return mapOf(
                "path" to pendingFile.path,
                "schemaVersion" to version,
                "bytes" to size,
                "displayName" to displayName(uri),
            )
        } catch (error: Exception) {
            pendingFile.delete()
            throw error
        }
    }

    private fun copyWithLimit(input: InputStream, dest: File): Long {
        dest.delete()
        var total = 0L
        try {
            FileOutputStream(dest).use { out ->
                input.use { ins ->
                    val buffer = ByteArray(BUFFER_SIZE)
                    while (true) {
                        val read = ins.read(buffer)
                        if (read < 0) break
                        total += read
                        if (total > MAX_BACKUP_BYTES) {
                            throw BackupException(
                                "large",
                                "Backup grande demais (limite de 64 MB).",
                            )
                        }
                        out.write(buffer, 0, read)
                    }
                }
            }
        } catch (error: Exception) {
            dest.delete()
            throw error
        }
        if (total <= 0) {
            dest.delete()
            throw BackupException("empty", "O arquivo está vazio.")
        }
        return total
    }

    /** Confere que o arquivo é um SQLite nosso e de versão compatível. */
    private fun validate(file: File): Int {
        if (!file.isFile || file.length() <= 0) {
            throw BackupException("empty", "O arquivo está vazio.")
        }
        if (file.length() > MAX_BACKUP_BYTES) {
            throw BackupException("large", "Backup grande demais (limite de 64 MB).")
        }
        val header = ByteArray(SQLITE_HEADER.size)
        file.inputStream().use { input ->
            if (input.read(header) != header.size ||
                !header.contentEquals(SQLITE_HEADER)
            ) {
                throw BackupException(
                    "format",
                    "Este arquivo não é um backup do Mascote.",
                )
            }
        }

        val version = try {
            val db = SQLiteDatabase.openDatabase(
                file.path,
                null,
                SQLiteDatabase.OPEN_READONLY,
            )
            db.use { database ->
                val schema = database.rawQuery("PRAGMA user_version", null)
                    .use { cursor ->
                        if (cursor.moveToFirst()) cursor.getInt(0) else 0
                    }
                if (schema < 1 || schema > CURRENT_SCHEMA) {
                    throw BackupException(
                        "schema",
                        "Backup de uma versão incompatível do app.",
                    )
                }
                val check = database.rawQuery("PRAGMA quick_check", null)
                    .use { cursor ->
                        if (cursor.moveToFirst()) cursor.getString(0) else ""
                    }
                if (check != "ok") {
                    throw BackupException(
                        "corrupt",
                        "O arquivo está corrompido.",
                    )
                }
                val expected = database.rawQuery(
                    "SELECT count(*) FROM sqlite_master WHERE type='table' " +
                        "AND name IN ('tasks','app_settings','books','projects')",
                    null,
                ).use { cursor ->
                    if (cursor.moveToFirst()) cursor.getInt(0) else 0
                }
                if (expected < 2) {
                    throw BackupException(
                        "format",
                        "Este banco não é do Mascote.",
                    )
                }
                schema
            }
        } catch (error: BackupException) {
            throw error
        } catch (error: Exception) {
            throw BackupException("corrupt", "Não foi possível abrir o backup.")
        }
        return version
    }

    private fun applyImport(call: MethodCall, result: MethodChannel.Result) {
        val rawPath = call.argument<String>("path") ?: ""
        val source = File(rawPath).canonicalFile
        val filesDir = activity.filesDir.canonicalFile
        // Só aceita o arquivo temporário que o próprio app criou.
        if (source.parentFile != filesDir || source.name != PENDING_DB) {
            result.error("path", "Origem de backup inválida.", null)
            return
        }
        replaceDatabase(source)
        source.delete()
        scheduleRestart()
        result.success(true)
    }

    private fun restorePreImport(result: MethodChannel.Result) {
        val source = File(activity.filesDir, PRE_IMPORT_DB)
        if (!source.isFile) {
            result.error("missing", "Não existe banco anterior guardado.", null)
            return
        }
        replaceDatabase(source)
        scheduleRestart()
        result.success(true)
    }

    /** Troca o banco atual pelo [source] validado, sem deixar WAL antigo para trás. */
    private fun replaceDatabase(source: File) {
        validate(source)
        val target = File(activity.filesDir, DB_NAME)
        val staging = File(activity.filesDir, "$DB_NAME.staging")
        staging.delete()
        source.inputStream().use { input ->
            FileOutputStream(staging).use { out ->
                input.copyTo(out, BUFFER_SIZE)
            }
        }
        if (!staging.setReadable(true, true)) {
            staging.delete()
            throw BackupException("write", "Não foi possível preparar o banco.")
        }
        // O WAL do banco antigo não pode ser aplicado ao novo.
        File(activity.filesDir, "$DB_NAME-wal").delete()
        File(activity.filesDir, "$DB_NAME-shm").delete()
        if (!staging.renameTo(target)) {
            staging.delete()
            throw BackupException("write", "Não foi possível trocar o banco.")
        }
    }

    // ------------------------------------------------------------------ info

    private fun info(): Map<String, Any?> {
        val pre = File(activity.filesDir, PRE_IMPORT_DB)
        val versionName = try {
            @Suppress("DEPRECATION")
            activity.packageManager
                .getPackageInfo(activity.packageName, 0)
                .versionName
        } catch (_: Exception) {
            null
        }
        return mapOf(
            "appVersion" to versionName,
            "schemaVersion" to CURRENT_SCHEMA,
            "preImportAt" to if (pre.isFile) pre.lastModified() else 0L,
            "preImportBytes" to if (pre.isFile) pre.length() else 0L,
            "lastExportAt" to prefs().getLong(KEY_LAST_EXPORT, 0L),
        )
    }

    private fun displayName(uri: Uri): String? = try {
        activity.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
            val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            if (index >= 0 && cursor.moveToFirst()) cursor.getString(index) else null
        }
    } catch (_: Exception) {
        null
    }

    private fun prefs() = activity.getSharedPreferences("backup", 0)

    private fun sanitizeFileName(raw: String?): String {
        val cleaned = (raw ?: DEFAULT_NAME)
            .replace(Regex("[^A-Za-z0-9._-]"), "_")
            .take(80)
        return if (cleaned.endsWith(".db")) cleaned else "$cleaned.db"
    }

    private fun scheduleRestart() {
        Handler(Looper.getMainLooper()).postDelayed({
            val intent = Intent(activity, MainActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TASK,
                )
            }
            activity.startActivity(intent)
            activity.finishAffinity()
            Process.killProcess(Process.myPid())
            kotlin.system.exitProcess(0)
        }, RESTART_DELAY_MS)
    }

    class BackupException(val code: String, override val message: String) :
        Exception(message)

    companion object {
        const val CHANNEL = "mascote/backup"
        private const val DB_NAME = "mascote.sqlite"
        private const val PRE_IMPORT_DB = "pre_import.db"
        private const val PENDING_DB = "import_pending.db"
        private const val DEFAULT_NAME = "mascote.db"

        /** Mesmo valor de `schemaVersion` em `app_database.dart`. */
        private const val CURRENT_SCHEMA = 4

        private const val MAX_BACKUP_BYTES = 64L * 1024 * 1024
        private const val BUFFER_SIZE = 64 * 1024
        private const val RESTART_DELAY_MS = 300L

        // Abaixo da faixa 0x0f00 que o Flutter usa para plugins.
        private const val REQ_EXPORT = 71
        private const val REQ_IMPORT = 72
        private const val KEY_LAST_EXPORT = "last_export_at"

        private val SQLITE_HEADER = "SQLite format 3\u0000".toByteArray(Charsets.US_ASCII)
    }
}
