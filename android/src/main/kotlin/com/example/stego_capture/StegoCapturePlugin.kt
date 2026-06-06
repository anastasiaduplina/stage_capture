package com.example.stego_capture

import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

private const val TAG = "StegoCapture"

class StegoCapturePlugin : FlutterPlugin, MethodCallHandler {

    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private val executor: ExecutorService = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "stego_capture")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        executor.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "overwriteImage" -> {
                val assetId = call.argument<String>("assetId")
                val bytes = call.argument<ByteArray>("bytes")
                if (assetId == null || bytes == null) {
                    result.error("INVALID_ARGS", "assetId and bytes are required", null)
                    return
                }
                executor.execute {
                    val outcome = try {
                        doOverwrite(assetId, bytes)
                    } catch (e: Exception) {
                        Log.e(TAG, "Unexpected error during overwrite", e)
                        "error:${e.message}"
                    }
                    mainHandler.post { result.success(outcome) }
                }
            }

            "canManageStorage" -> {
                val can = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    Environment.isExternalStorageManager()
                } else {
                    true
                }
                result.success(can)
            }

            "getAssetInfo" -> {
                val assetId = call.argument<String>("assetId")
                if (assetId == null) {
                    result.error("INVALID_ARGS", "assetId is required", null)
                    return
                }
                executor.execute {
                    val info = try {
                        getAssetInfo(assetId)
                    } catch (e: Exception) {
                        null
                    }
                    mainHandler.post { result.success(info) }
                }
            }

            else -> result.notImplemented()
        }
    }

    private fun doOverwrite(assetId: String, bytes: ByteArray): String {
        val idLong = assetId.toLongOrNull()
            ?: return "fallback".also { Log.w(TAG, "Invalid assetId: $assetId") }

        val uri = ContentUris.withAppendedId(
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            idLong
        )

        Log.d(TAG, "doOverwrite: assetId=$assetId uri=$uri API=${Build.VERSION.SDK_INT}")

        return when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.R -> {
                if (Environment.isExternalStorageManager()) {
                    overwriteViaFilePath(uri, bytes)
                } else {
                    Log.i(TAG, "doOverwrite: MANAGE_EXTERNAL_STORAGE not granted, deferring")
                    "needs_manage_storage"
                }
            }

            Build.VERSION.SDK_INT == Build.VERSION_CODES.Q -> {
                overwriteViaOutputStream(uri, bytes)
                    .takeIf { it == "success" }
                    ?: overwriteViaFilePath(uri, bytes)
            }

            else -> overwriteViaFilePath(uri, bytes)
        }
    }

    private fun overwriteViaOutputStream(uri: Uri, bytes: ByteArray): String {
        return try {
            val cr = context.contentResolver

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val pendingValues = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                cr.update(uri, pendingValues, null, null)
            }

            cr.openOutputStream(uri, "wt")?.use { os ->
                os.write(bytes)
            } ?: run {
                Log.w(TAG, "openOutputStream returned null for $uri")
                return "fallback"
            }

            val doneValues = ContentValues().apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                put(MediaStore.MediaColumns.SIZE, bytes.size.toLong())
                put(MediaStore.MediaColumns.DATE_MODIFIED, System.currentTimeMillis() / 1000)
            }
            cr.update(uri, doneValues, null, null)
            cr.notifyChange(uri, null)

            Log.d(TAG, "overwriteViaOutputStream: success (${bytes.size} B)")
            "success"
        } catch (e: SecurityException) {
            Log.w(TAG, "overwriteViaOutputStream: SecurityException — $e")
            "needs_manage_storage"
        } catch (e: Exception) {
            Log.w(TAG, "overwriteViaOutputStream: failed — $e")
            "fallback"
        }
    }

    private fun overwriteViaFilePath(uri: Uri, bytes: ByteArray): String {
        val path = queryDataColumn(uri)
        if (path == null) {
            Log.w(TAG, "overwriteViaFilePath: DATA column null for $uri")
            return "fallback"
        }

        val file = File(path)
        if (!file.exists()) {
            Log.w(TAG, "overwriteViaFilePath: file not found: $path")
            return "fallback"
        }

        return try {
            file.writeBytes(bytes)

            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.SIZE, bytes.size.toLong())
                put(MediaStore.MediaColumns.DATE_MODIFIED, System.currentTimeMillis() / 1000)
            }
            context.contentResolver.update(uri, values, null, null)
            context.contentResolver.notifyChange(uri, null)

            Log.d(TAG, "overwriteViaFilePath: success path=$path (${bytes.size} B)")
            "success"
        } catch (e: SecurityException) {
            Log.w(TAG, "overwriteViaFilePath: SecurityException — $e")
            "needs_manage_storage"
        } catch (e: Exception) {
            Log.w(TAG, "overwriteViaFilePath: failed — $e")
            "fallback"
        }
    }

    private fun getAssetInfo(assetId: String): Map<String, String?>? {
        val idLong = assetId.toLongOrNull() ?: return null
        val uri = ContentUris.withAppendedId(
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            idLong
        )
        val projection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            arrayOf(
                MediaStore.MediaColumns.DISPLAY_NAME,
                MediaStore.MediaColumns.RELATIVE_PATH,
                MediaStore.MediaColumns.MIME_TYPE,
            )
        } else {
            arrayOf(
                MediaStore.MediaColumns.DISPLAY_NAME,
                MediaStore.MediaColumns.MIME_TYPE,
                MediaStore.MediaColumns.DATA,
            )
        }

        return try {
            context.contentResolver.query(uri, projection, null, null, null)?.use { cursor ->
                if (!cursor.moveToFirst()) return null
                val nameIdx = cursor.getColumnIndex(MediaStore.MediaColumns.DISPLAY_NAME)
                val mimeIdx = cursor.getColumnIndex(MediaStore.MediaColumns.MIME_TYPE)

                val relPath: String? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val relIdx = cursor.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
                    if (relIdx >= 0) cursor.getString(relIdx) else null
                } else {
                    val dataIdx = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                    val dataPath = if (dataIdx >= 0) cursor.getString(dataIdx) else null
                    deriveRelativePathFromAbsolute(dataPath)
                }

                mapOf(
                    "displayName" to if (nameIdx >= 0) cursor.getString(nameIdx) else null,
                    "relativePath" to relPath,
                    "mimeType" to if (mimeIdx >= 0) cursor.getString(mimeIdx) else null,
                )
            }
        } catch (e: Exception) {
            Log.w(TAG, "getAssetInfo: failed for id=$assetId — $e")
            null
        }
    }

    private fun queryDataColumn(uri: Uri): String? {
        return try {
            val projection = arrayOf(MediaStore.MediaColumns.DATA)
            context.contentResolver.query(uri, projection, null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                    if (idx >= 0) cursor.getString(idx) else null
                } else null
            }
        } catch (e: Exception) {
            null
        }
    }

    private fun deriveRelativePathFromAbsolute(absolutePath: String?): String? {
        if (absolutePath == null) return null
        val externalRoot = Environment.getExternalStorageDirectory().absolutePath
        return if (absolutePath.startsWith(externalRoot)) {
            val relative = absolutePath.removePrefix(externalRoot).trimStart('/')
            val lastSlash = relative.lastIndexOf('/')
            if (lastSlash >= 0) relative.substring(0, lastSlash + 1) else null
        } else null
    }
}
