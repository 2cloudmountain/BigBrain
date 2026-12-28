package com.cloudmountain.bigbrain

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log

/**
 * Keeps the app alive while courses are being prepared.
 *
 * It does no work itself: the generation runs in Dart. A "foreground" service
 * only tells Android that the user is waiting for something, so that the app
 * is neither frozen nor closed when it leaves the screen. In exchange, Android
 * requires a notification.
 *
 * Everything here runs on the main thread, so no lock is needed.
 */
class GenerationService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val current = progress
        // Nothing left to do: the work ended before the service started.
        if (current == null || !enterForeground(current)) stopSelf()
        // Not started again by Android after a crash: without the Dart side,
        // it would keep an empty app alive.
        return START_NOT_STICKY
    }

    private fun enterForeground(progress: Progress): Boolean = try {
        val notification = GenerationNotifications.progress(this, progress)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                GenerationNotifications.PROGRESS_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
            )
        } else {
            startForeground(GenerationNotifications.PROGRESS_ID, notification)
        }
        instance = this
        keepAwake()
        true
    } catch (error: RuntimeException) {
        // The app has just left the screen, or the daily limit is reached. The
        // generation goes on without the service, as long as Android lets it.
        Log.w(TAG, "Not in the foreground: ${error.javaClass.simpleName}")
        false
    }

    /**
     * A foreground service does not stop the processor from sleeping when the
     * screen is off: the answer of the AI would wait until the next wake-up,
     * and the connection could be cut (and the call paid again).
     *
     * Called at each step: the time limit starts again. It is only a safety
     * net, the lock is released with the service.
     */
    private fun keepAwake() {
        val lock = wakeLock
            ?: getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "BigBrain:GenerationService")
                .apply { setReferenceCounted(false) }
                .also { wakeLock = it }
        lock.acquire(STEP_LIMIT_MS)
    }

    /** Android 15+: 6 hours per day at most. Not stopping would be a crash. */
    override fun onTimeout(startId: Int, fgsType: Int) {
        if (instance === this) instance = null
        stopSelf()
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        wakeLock?.let { if (it.isHeld) it.release() }
        super.onDestroy()
    }

    companion object {
        private const val TAG = "GenerationService"

        /** Longer than one AI call with all its new attempts. */
        private const val STEP_LIMIT_MS = 20 * 60 * 1000L

        /** What to show. null: no generation is running. */
        private var progress: Progress? = null

        /** The service, once in the foreground. */
        private var instance: GenerationService? = null

        val isWorking get() = progress != null

        /** Starts the service, or changes its notification. */
        fun update(context: Context, newProgress: Progress) {
            progress = newProgress
            val service = instance
            if (service == null) {
                ensureStarted(context)
            } else {
                // Not startForeground again: Android could refuse it while the
                // app is in the background.
                GenerationNotifications.updateProgress(context, newProgress)
                service.keepAwake()
            }
        }

        /**
         * Also called each time the app comes back to the screen: Android may
         * have refused the service while it was in the background.
         *
         * startService and not startForegroundService: the latter crashes the
         * app if the service does not show its notification in time. It is only
         * needed to start from the background, which is forbidden anyway.
         */
        fun ensureStarted(context: Context) {
            if (progress == null || instance != null) return
            try {
                context.startService(Intent(context, GenerationService::class.java))
            } catch (error: RuntimeException) {
                Log.w(TAG, "Not started: ${error.javaClass.simpleName}")
            }
        }

        /** Shows the notification again, if a generation is running. */
        fun refresh(context: Context) {
            progress?.let { update(context, it) }
        }

        /** Stops the service: its notification disappears with it. */
        fun stop(context: Context) {
            progress = null
            instance = null
            context.stopService(Intent(context, GenerationService::class.java))
        }
    }
}
