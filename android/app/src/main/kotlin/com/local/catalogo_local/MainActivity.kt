package com.local.catalogo_local

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private val channelName = "catalogo_nativo"
    private val pickImageRequestCode = 4101
    private var pendingPickResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "getDirectories" -> result.success(
                    mapOf(
                        "filesDir" to filesDir.absolutePath,
                        "cacheDir" to cacheDir.absolutePath
                    )
                )
                "pickImage" -> startPickImage(result)
                "shareImages" -> {
                    val paths = call.argument<List<String>>("paths") ?: emptyList()
                    val whatsapp = call.argument<Boolean>("whatsapp") ?: false
                    shareImages(paths, whatsapp, result)
                }
                "saveToGallery" -> {
                    val paths = call.argument<List<String>>("paths") ?: emptyList()
                    saveToGallery(paths, result)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun startPickImage(result: MethodChannel.Result) {
        if (pendingPickResult != null) {
            result.error("busy", "Ya hay una selección en curso", null)
            return
        }
        pendingPickResult = result
        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
            type = "image/*"
            addCategory(Intent.CATEGORY_OPENABLE)
        }
        try {
            startActivityForResult(intent, pickImageRequestCode)
        } catch (e: ActivityNotFoundException) {
            pendingPickResult = null
            result.error("no_picker", "No se encontró galería de imágenes", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickImageRequestCode) return

        val pending = pendingPickResult
        pendingPickResult = null
        if (pending == null) return

        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            pending.success(null)
            return
        }

        thread {
            try {
                val path = saveScaledPhoto(uri)
                runOnUiThread { pending.success(path) }
            } catch (e: Exception) {
                runOnUiThread { pending.error("read_error", e.message ?: "Error al leer la foto", null) }
            }
        }
    }

    private fun saveScaledPhoto(uri: Uri): String {
        val resolver = contentResolver
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            throw Exception("Formato de imagen no soportado")
        }

        val maxDim = 1400
        var sample = 1
        val largest = maxOf(bounds.outWidth, bounds.outHeight)
        while (largest / (sample * 2) > maxDim) sample *= 2

        val opts = BitmapFactory.Options().apply { inSampleSize = sample }
        var bitmap = resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, opts) }
            ?: throw Exception("No se pudo abrir la foto")

        if (Build.VERSION.SDK_INT >= 24) {
            val orientation = resolver.openInputStream(uri)?.use {
                ExifInterface(it).getAttributeInt(
                    ExifInterface.TAG_ORIENTATION,
                    ExifInterface.ORIENTATION_NORMAL
                )
            } ?: ExifInterface.ORIENTATION_NORMAL
            val matrix = Matrix()
            when (orientation) {
                ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
                ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
                ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
            }
            if (!matrix.isIdentity) {
                val rotated = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
                if (rotated != bitmap) {
                    bitmap.recycle()
                    bitmap = rotated
                }
            }
        }

        val scale = minOf(1f, maxDim.toFloat() / maxOf(bitmap.width, bitmap.height))
        if (scale < 1f) {
            val scaled = Bitmap.createScaledBitmap(
                bitmap,
                (bitmap.width * scale).toInt(),
                (bitmap.height * scale).toInt(),
                true
            )
            if (scaled != bitmap) {
                bitmap.recycle()
                bitmap = scaled
            }
        }

        val dir = File(filesDir, "catalogo/fotos").apply { mkdirs() }
        val outFile = File(dir, "foto_${System.currentTimeMillis()}_${(1000..9999).random()}.jpg")
        FileOutputStream(outFile).use { bitmap.compress(Bitmap.CompressFormat.JPEG, 92, it) }
        bitmap.recycle()
        return outFile.absolutePath
    }

    private fun shareImages(paths: List<String>, whatsapp: Boolean, result: MethodChannel.Result) {
        if (paths.isEmpty()) {
            result.error("empty", "No hay imágenes para compartir", null)
            return
        }
        try {
            val uris = ArrayList(paths.map {
                FileProvider.getUriForFile(this, "$packageName.fileprovider", File(it))
            })
            val intent = Intent(if (uris.size == 1) Intent.ACTION_SEND else Intent.ACTION_SEND_MULTIPLE).apply {
                type = "image/png"
                if (uris.size == 1) {
                    putExtra(Intent.EXTRA_STREAM, uris[0])
                } else {
                    putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                }
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                clipData = ClipData.newRawUri("catalogo", uris[0]).apply {
                    for (i in 1 until uris.size) addItem(ClipData.Item(uris[i]))
                }
                if (whatsapp) setPackage("com.whatsapp")
            }
            try {
                startActivity(intent)
            } catch (e: ActivityNotFoundException) {
                val fallback = Intent(intent).apply { setPackage(null) }
                startActivity(Intent.createChooser(fallback, "Compartir catálogo"))
            }
            result.success(true)
        } catch (e: Exception) {
            result.error("share_error", e.message ?: "No se pudo compartir", null)
        }
    }

    private fun saveToGallery(paths: List<String>, result: MethodChannel.Result) {
        thread {
            var saved = 0
            try {
                for (path in paths) {
                    val file = File(path)
                    if (!file.exists()) continue
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        val values = ContentValues().apply {
                            put(MediaStore.Images.Media.DISPLAY_NAME, file.name)
                            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                            put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Catálogo")
                            put(MediaStore.Images.Media.IS_PENDING, 1)
                        }
                        val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                        if (uri != null) {
                            contentResolver.openOutputStream(uri)?.use { out ->
                                file.inputStream().use { input -> input.copyTo(out) }
                            }
                            values.clear()
                            values.put(MediaStore.Images.Media.IS_PENDING, 0)
                            contentResolver.update(uri, values, null, null)
                            saved++
                        }
                    } else {
                        val uri = MediaStore.Images.Media.insertImage(
                            contentResolver, path, file.nameWithoutExtension, "Catálogo de productos"
                        )
                        if (uri != null) saved++
                    }
                }
                runOnUiThread { result.success(saved) }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error("save_error", e.message ?: "No se pudieron guardar las imágenes", null)
                }
            }
        }
    }
}
