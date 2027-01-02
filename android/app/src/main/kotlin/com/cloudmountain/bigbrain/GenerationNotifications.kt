package com.cloudmountain.bigbrain

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/** What the progress notification says. generationId: null if there are several. */
data class Progress(val title: String, val text: String?, val generationId: Long?)

/** Builds and shows the notifications about the generations. */
object GenerationNotifications {
    const val PROGRESS_ID = 1

    /** The actions of the intents sent by a tap (see MainActivity). */
    const val ACTION_PROGRESS = "com.cloudmountain.bigbrain.OPEN_PROGRESS"
    const val ACTION_COURSE = "com.cloudmountain.bigbrain.OPEN_COURSE"
    const val ACTION_COURSES = "com.cloudmountain.bigbrain.OPEN_COURSES"
    const val EXTRA_GENERATION_ID = "generationId"

    private const val PROGRESS_CHANNEL = "generation_progress"
    private const val OUTCOME_CHANNEL = "generation_outcome"

    /** Keeps the ids of the outcomes (one per generation) apart from PROGRESS_ID. */
    private const val OUTCOME_TAG = "outcome"

    /** The ongoing notification, attached to the service. */
    fun progress(context: Context, progress: Progress): Notification {
        val id = progress.generationId
        val builder = builder(context, PROGRESS_CHANNEL)
            .setContentTitle(progress.title)
            .setContentText(progress.text)
            .setContentIntent(
                if (id == null) {
                    tapIntent(context, ACTION_COURSES, 0)
                } else {
                    tapIntent(context, ACTION_PROGRESS, id)
                },
            )
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setProgress(0, 0, true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            // Generic text, no content of the course: fine on the lock screen.
            .setVisibility(Notification.VISIBILITY_PUBLIC)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Otherwise Android waits 10 seconds before showing it.
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        return builder.build()
    }

    /** Replaces the notification of the service: it has the same id. */
    fun updateProgress(context: Context, progress: Progress) =
        manager(context).notify(PROGRESS_ID, progress(context, progress))

    /** "Course ready", or a failure. opensCourse: what a tap opens. */
    fun showOutcome(
        context: Context,
        generationId: Long,
        title: String,
        text: String,
        opensCourse: Boolean,
    ) {
        val action = if (opensCourse) ACTION_COURSE else ACTION_PROGRESS
        // Shown instead on a locked screen, if the user hides private content.
        val lockScreen = builder(context, OUTCOME_CHANNEL).setContentTitle(title).build()
        val notification = builder(context, OUTCOME_CHANNEL)
            .setContentTitle(title)
            .setContentText(text)
            .setContentIntent(tapIntent(context, action, generationId))
            .setAutoCancel(true)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setPublicVersion(lockScreen)
            .build()
        manager(context).notify(OUTCOME_TAG, generationId.toInt(), notification)
    }

    /** Does nothing if the user has already removed it. */
    fun hideOutcome(context: Context, generationId: Long) =
        manager(context).cancel(OUTCOME_TAG, generationId.toInt())

    private fun builder(context: Context, channel: String): Notification.Builder {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            createChannels(context)
            Notification.Builder(context, channel)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        return builder.setSmallIcon(R.drawable.ic_notification)
    }

    /** Does nothing for the channels that already exist. */
    private fun createChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        manager(context).createNotificationChannels(
            listOf(
                // LOW: no sound for the progress.
                NotificationChannel(
                    PROGRESS_CHANNEL,
                    context.getString(R.string.channel_progress),
                    NotificationManager.IMPORTANCE_LOW,
                ).apply { setShowBadge(false) },
                NotificationChannel(
                    OUTCOME_CHANNEL,
                    context.getString(R.string.channel_outcome),
                    NotificationManager.IMPORTANCE_DEFAULT,
                ),
            ),
        )
    }

    /**
     * A tap opens MainActivity directly.
     *
     * CLEAR_TOP and SINGLE_TOP together: the existing MainActivity receives the
     * tap, even when the camera or the file picker is above it. Without them a
     * second MainActivity could be created, with a second Dart side that would
     * start the same generations again, and pay for them twice.
     */
    private fun tapIntent(context: Context, action: String, generationId: Long): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .setAction(action)
            .putExtra(EXTRA_GENERATION_ID, generationId)
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
        return PendingIntent.getActivity(
            context,
            // One request code per generation: otherwise they would all share
            // the same intent, and open the same one.
            generationId.toInt(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun manager(context: Context) =
        context.getSystemService(NotificationManager::class.java)
}
