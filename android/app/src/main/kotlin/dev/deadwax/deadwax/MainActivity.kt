package dev.deadwax.deadwax

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val CHANNEL_NAME = "dev.deadwax.deadwax/android_storage"
        private const val PERMISSION_REQUEST_CODE = 4410
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppFilesDir" -> {
                        result.success(applicationContext.filesDir.absolutePath)
                    }
                    "getStorageAccessState" -> {
                        result.success(buildStorageAccessMap())
                    }
                    "requestStorageAccess" -> {
                        val openAllFilesSettings =
                            call.argument<Boolean>("openAllFilesSettings") ?: true
                        requestRuntimeAndAllFilesAccess(openAllFilesSettings)
                        result.success(buildStorageAccessMap())
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun buildStorageAccessMap(): Map<String, Any> {
        val sdkInt = Build.VERSION.SDK_INT
        val hasAllFiles = if (sdkInt >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.READ_EXTERNAL_STORAGE
            ) == PackageManager.PERMISSION_GRANTED
        }

        val hasMediaAudio = if (sdkInt >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.READ_MEDIA_AUDIO
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.READ_EXTERNAL_STORAGE
            ) == PackageManager.PERMISSION_GRANTED
        }

        return mapOf(
            "hasAllFilesAccess" to hasAllFiles,
            "hasMediaAudioAccess" to (hasAllFiles || hasMediaAudio),
            "sdkInt" to sdkInt
        )
    }

    private fun requestRuntimeAndAllFilesAccess(openAllFilesSettings: Boolean) {
        val sdkInt = Build.VERSION.SDK_INT
        val missingRuntimePermissions = mutableListOf<String>()

        if (sdkInt >= Build.VERSION_CODES.TIRAMISU) {
            if (ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.POST_NOTIFICATIONS
                ) != PackageManager.PERMISSION_GRANTED
            ) {
                missingRuntimePermissions.add(Manifest.permission.POST_NOTIFICATIONS)
            }
            if (ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.READ_MEDIA_AUDIO
                ) != PackageManager.PERMISSION_GRANTED
            ) {
                missingRuntimePermissions.add(Manifest.permission.READ_MEDIA_AUDIO)
            }
            if (ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.READ_MEDIA_IMAGES
                ) != PackageManager.PERMISSION_GRANTED
            ) {
                missingRuntimePermissions.add(Manifest.permission.READ_MEDIA_IMAGES)
            }
        } else {
            if (ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.READ_EXTERNAL_STORAGE
                ) != PackageManager.PERMISSION_GRANTED
            ) {
                missingRuntimePermissions.add(Manifest.permission.READ_EXTERNAL_STORAGE)
            }
        }

        if (missingRuntimePermissions.isNotEmpty()) {
            ActivityCompat.requestPermissions(
                this,
                missingRuntimePermissions.toTypedArray(),
                PERMISSION_REQUEST_CODE
            )
        }

        if (openAllFilesSettings &&
            sdkInt >= Build.VERSION_CODES.R &&
            !Environment.isExternalStorageManager()
        ) {
            try {
                val appIntent = Intent(
                    Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                    Uri.parse("package:$packageName")
                )
                startActivity(appIntent)
            } catch (_: Exception) {
                try {
                    startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
                } catch (_: Exception) {
                    // Best-effort settings launch; fallback runtime permissions still apply.
                }
            }
        }
    }
}
