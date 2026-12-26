package ph.warang.app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.system.ErrnoException
import android.system.OsConstants
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import kotlin.concurrent.thread

/**
 * Moves backup archives between the app and a place the person picks in the
 * system file picker. The picker needs no storage permission, and it reaches
 * cloud apps such as Google Drive.
 *
 * Both methods answer `true` when the copy is complete and `false` when the
 * person closed the picker. Failures use the codes `no_space`, `not_a_backup`,
 * and `failed`.
 */
class BackupFiles(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private class Pending(val requestCode: Int, val file: File, val result: MethodChannel.Result)

    private class NotABackupException : IOException()

    private val main = Handler(Looper.getMainLooper())
    private var pending: Pending? = null

    init {
        MethodChannel(messenger, "ph.warang.app/backup_files").setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val file = File(call.argument<String>("path") ?: return result.notImplemented())
        when (call.method) {
            "save" -> launch(
                Pending(SAVE_REQUEST, file, result),
                Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .setType("application/zip")
                    .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name")),
            )
            // Some file apps do not know the type of a ZIP file, so every file
            // is offered and the contents decide.
            "open" -> launch(
                Pending(OPEN_REQUEST, file, result),
                Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*"),
            )
            else -> result.notImplemented()
        }
    }

    private fun launch(request: Pending, intent: Intent) {
        if (pending != null) {
            request.result.error("failed", "A file picker is already open", null)
            return
        }
        pending = request
        try {
            activity.startActivityForResult(
                intent.addCategory(Intent.CATEGORY_OPENABLE),
                request.requestCode,
            )
        } catch (error: ActivityNotFoundException) {
            pending = null
            request.result.error("failed", "This phone has no file picker", null)
        }
    }

    /** Returns true when the result belongs to this class. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != SAVE_REQUEST && requestCode != OPEN_REQUEST) return false
        // Null when Android closed the app behind the picker: the job that
        // asked is gone, so there is nothing to finish.
        val request = pending ?: return true
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            request.result.success(false)
            return true
        }
        thread(name = "warang-backup-copy") {
            val answer: () -> Unit = try {
                if (requestCode == SAVE_REQUEST) save(request.file, uri) else open(uri, request.file)
                ({ request.result.success(true) })
            } catch (error: Exception) {
                ({ request.result.error(codeFor(error), error.message, null) })
            }
            main.post(answer)
        }
        return true
    }

    private fun save(source: File, uri: Uri) {
        try {
            val output = activity.contentResolver.openOutputStream(uri, "wt")
                ?: throw IOException("The chosen place cannot be written")
            source.inputStream().use { input -> output.use { copy(input, it) } }
        } catch (error: Exception) {
            // Half a backup must not look like a backup.
            try {
                DocumentsContract.deleteDocument(activity.contentResolver, uri)
            } catch (_: Exception) {
                // Not every place allows this.
            }
            throw error
        }
    }

    private fun open(uri: Uri, destination: File) {
        val input = activity.contentResolver.openInputStream(uri)
            ?: throw IOException("The chosen file cannot be read")
        input.use {
            // Looks at the start first, so a large video picked by mistake is
            // refused at once and does not fill the phone.
            val start = ByteArray(ZIP_START.size)
            var filled = 0
            while (filled < start.size) {
                val count = it.read(start, filled, start.size - filled)
                if (count < 0) break
                filled += count
            }
            if (!start.contentEquals(ZIP_START)) throw NotABackupException()
            destination.outputStream().use { output ->
                output.write(start)
                copy(it, output)
            }
        }
    }

    private fun copy(input: InputStream, output: OutputStream) {
        input.copyTo(output, 256 * 1024)
        output.flush()
    }

    private fun codeFor(error: Exception): String {
        val cause = error.cause
        return when {
            error is NotABackupException -> "not_a_backup"
            cause is ErrnoException && cause.errno == OsConstants.ENOSPC -> "no_space"
            else -> "failed"
        }
    }

    private companion object {
        const val SAVE_REQUEST = 7301
        const val OPEN_REQUEST = 7302
        val ZIP_START = byteArrayOf(0x50, 0x4B, 0x03, 0x04)
    }
}
