package com.cloudmountain.bigbrain

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The only screen of Android: Flutter draws the whole app in it.
 *
 * It also links the Dart side to the service and the notifications. The Dart
 * side of this channel is android_generation_background.dart.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var noteFolders: NoteFolderReader? = null

    /** The last tapped notification, until Dart takes it. */
    private var pendingTap: Map<String, Any>? = null

    /** To answer Dart once the user has answered Android. */
    private var permissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Not after a rebuild of the activity: this tap was already handled.
        if (savedInstanceState == null) readTap(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        readTap(intent)
        if (pendingTap != null) channel?.invokeMethod("tapped", null)
    }

    override fun onResume() {
        super.onResume()
        GenerationService.ensureStarted(this)
    }

    /**
     * "Back" on the first screen, before Android 12: closing the activity would
     * stop the generation. The app goes to the background instead, as it always
     * does on the recent versions.
     */
    override fun popSystemNavigator(): Boolean =
        GenerationService.isWorking && moveTaskToBack(true)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        active = this
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler(::onCall)
        }
        noteFolders = NoteFolderReader(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    @Deprecated("Deprecated by Android, but the only way with this kind of activity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (noteFolders?.onActivityResult(requestCode, resultCode, data) == true) return
        // The plugins also wait for their answers.
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    /** The Dart side ends here, and the generations with it. */
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        noteFolders?.close()
        noteFolders = null
        permissionResult = null
        // Unless another MainActivity has already taken over.
        if (active === this) {
            active = null
            GenerationService.stop(applicationContext)
        }
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "showProgress" -> {
                    GenerationService.update(
                        applicationContext,
                        Progress(
                            title = call.argument<String>("title")!!,
                            text = call.argument<String>("text"),
                            generationId = call.argument<Number>("generationId")?.toLong(),
                        ),
                    )
                    result.success(null)
                }
                "hideProgress" -> {
                    GenerationService.stop(applicationContext)
                    result.success(null)
                }
                "showOutcome" -> {
                    GenerationNotifications.showOutcome(
                        applicationContext,
                        generationId = call.argument<Number>("generationId")!!.toLong(),
                        title = call.argument<String>("title")!!,
                        text = call.argument<String>("text")!!,
                        opensCourse = call.argument<Boolean>("opensCourse")!!,
                    )
                    result.success(null)
                }
                "hideOutcome" -> {
                    GenerationNotifications.hideOutcome(
                        applicationContext,
                        generationId = call.argument<Number>("generationId")!!.toLong(),
                    )
                    result.success(null)
                }
                "takePermissionQuestion" -> result.success(takePermissionQuestion())
                "requestPermission" -> requestPermission(result)
                "takeTap" -> {
                    result.success(pendingTap)
                    pendingTap = null
                }
                else -> result.notImplemented()
            }
        } catch (error: RuntimeException) {
            // Dart writes it in its log and goes on.
            result.error("native", error.javaClass.simpleName, null)
        }
    }

    /** Any app can send an intent here: only what looks like ours is kept. */
    private fun readTap(intent: Intent?) {
        if (intent == null) return
        // The app reopened from the list of recent apps receives its first
        // intent again: this tap was already handled.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        val target = when (intent.action) {
            GenerationNotifications.ACTION_PROGRESS -> "progress"
            GenerationNotifications.ACTION_COURSE -> "course"
            GenerationNotifications.ACTION_COURSES -> "courses"
            else -> return
        }
        val id = intent.getLongExtra(GenerationNotifications.EXTRA_GENERATION_ID, 0)
        if (id <= 0 && target != "courses") return
        pendingTap = mapOf("target" to target, "generationId" to id)
    }

    private fun mustAskPermission() =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED

    /** True only once in the life of the app: the user is not asked again. */
    private fun takePermissionQuestion(): Boolean {
        val preferences = getSharedPreferences("notifications", Context.MODE_PRIVATE)
        if (!mustAskPermission() || preferences.getBoolean(ASKED, false)) return false
        preferences.edit().putBoolean(ASKED, true).apply()
        return true
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (!mustAskPermission() || permissionResult != null) {
            result.success(null)
            return
        }
        permissionResult = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            PERMISSION_REQUEST,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != PERMISSION_REQUEST) return
        // The service started before the answer: show its notification now.
        GenerationService.refresh(applicationContext)
        permissionResult?.success(null)
        permissionResult = null
    }

    private companion object {
        const val CHANNEL = "com.cloudmountain.bigbrain/generation"
        const val ASKED = "permissionAsked"

        /** Any number that the plugins do not use. */
        const val PERMISSION_REQUEST = 7301

        /** The activity whose Dart side is running. */
        var active: MainActivity? = null
    }
}
