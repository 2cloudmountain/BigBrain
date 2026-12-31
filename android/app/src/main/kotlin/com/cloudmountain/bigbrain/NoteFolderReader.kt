package com.cloudmountain.bigbrain

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/**
 * Lets the user choose a folder, and reads the notes inside it. NoteFolderWriter
 * writes there.
 *
 * The folder picker of Android gives access to this folder only, until the app
 * is closed: no permission is needed. The Dart sides are note_picker.dart
 * and note_writer.dart.
 */
class NoteFolderReader(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, CHANNEL).apply {
        setMethodCallHandler(::onCall)
    }

    /** Reading files here never blocks the screen. One thread: one at a time. */
    private val executor = Executors.newSingleThreadExecutor()
    private val mainThread = Handler(Looper.getMainLooper())

    private val writer = NoteFolderWriter(activity.contentResolver)

    /** To answer Dart once the user has chosen. */
    private var chooseResult: MethodChannel.Result? = null

    /**
     * Number of the present exploration. Another one, or a cancel, changes it:
     * the old one then stops. Atomic: the two threads see the same value.
     */
    private val exploration = AtomicInteger()

    fun close() {
        exploration.incrementAndGet()
        channel.setMethodCallHandler(null)
        chooseResult = null
        executor.shutdown()
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "chooseFolder" -> chooseFolder(result)
            "list" -> {
                val number = exploration.incrementAndGet()
                val tree = Uri.parse(call.argument<String>("tree")!!)
                val maxNotes = call.argument<Int>("maxNotes")!!
                inBackground(result) { list(tree, maxNotes, number) }
            }
            "read" -> {
                val tree = Uri.parse(call.argument<String>("tree")!!)
                val id = call.argument<String>("id")!!
                val maxBytes = call.argument<Int>("maxBytes")!!
                inBackground(result) { read(tree, id, maxBytes) }
            }
            "cancel" -> {
                exploration.incrementAndGet()
                result.success(null)
            }
            "createFolder" -> {
                val tree = Uri.parse(call.argument<String>("tree")!!)
                val folder = call.argument<String>("folder")
                val name = call.argument<String>("name")!!
                inBackground(result) { writer.createFolder(tree, folder, name) }
            }
            "createNote" -> {
                val tree = Uri.parse(call.argument<String>("tree")!!)
                val folder = call.argument<String>("folder")
                val name = call.argument<String>("name")!!
                val bytes = call.argument<ByteArray>("bytes")!!
                inBackground(result) {
                    writer.createNote(tree, folder, name, bytes)
                    null
                }
            }
            "deleteFolder" -> {
                val tree = Uri.parse(call.argument<String>("tree")!!)
                val folder = call.argument<String>("folder")!!
                inBackground(result) {
                    writer.deleteFolder(tree, folder)
                    null
                }
            }
            else -> result.notImplemented()
        }
    }

    /** Does [work] in the other thread, then answers in the main one. */
    private fun inBackground(result: MethodChannel.Result, work: () -> Any?) {
        executor.execute {
            val answer = runCatching(work)
            mainThread.post {
                answer.fold(
                    onSuccess = { result.success(it) },
                    onFailure = {
                        val code = when (it) {
                            is StopException -> it.code
                            is NoteFolderWriter.WriteException -> it.code
                            else -> "native"
                        }
                        result.error(code, (it.cause ?: it).javaClass.simpleName, null)
                    },
                )
            }
        }
    }

    private fun chooseFolder(result: MethodChannel.Result) {
        if (chooseResult != null) {
            // Double tap: the picker is already opening.
            result.success(null)
            return
        }
        try {
            @Suppress("DEPRECATION") // The new way needs another kind of activity.
            activity.startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT_TREE),
                REQUEST,
            )
            chooseResult = result
        } catch (error: ActivityNotFoundException) {
            result.error("native", error.javaClass.simpleName, null)
        }
    }

    /** Returns true if this answer was for this class. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST) return false
        val result = chooseResult ?: return true
        chooseResult = null
        val tree = data?.data
        if (resultCode != Activity.RESULT_OK || tree == null) {
            result.success(null)
        } else {
            inBackground(result) {
                mapOf("tree" to tree.toString(), "name" to nameOf(tree))
            }
        }
        return true
    }

    private fun nameOf(tree: Uri): String {
        val rootId = DocumentsContract.getTreeDocumentId(tree)
        val root = DocumentsContract.buildDocumentUriUsingTree(tree, rootId)
        val name = activity.contentResolver
            .query(root, arrayOf(Document.COLUMN_DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null }
        return name?.trim()?.ifEmpty { null } ?: "Notes"
    }

    private class StopException(val code: String) : Exception()

    private class Folder(val id: String, val path: List<String>)

    /** The .md files at any depth, and the folders that could not be read. */
    private fun list(tree: Uri, maxNotes: Int, number: Int): Map<String, Any> {
        val notes = mutableListOf<Map<String, Any?>>()
        val unreadable = mutableListOf<String>()
        val rootId = DocumentsContract.getTreeDocumentId(tree)
        // A storage app could show a folder inside itself: each one only once.
        val seen = mutableSetOf(rootId)
        val waiting = ArrayDeque(listOf(Folder(rootId, emptyList())))
        while (true) {
            val folder = waiting.removeFirstOrNull() ?: break
            try {
                forEachChild(tree, folder.id, number) { id, name, isFolder, size ->
                    if (name.startsWith(".")) return@forEachChild
                    if (isFolder) {
                        if (seen.add(id)) waiting.add(Folder(id, folder.path + name))
                        if (seen.size > MAX_FOLDERS) throw StopException("tooMany")
                    } else if (name.endsWith(".md", ignoreCase = true)) {
                        if (notes.size == maxNotes) throw StopException("tooMany")
                        notes += mapOf(
                            "id" to id,
                            "name" to name,
                            "folders" to folder.path,
                            "size" to size,
                        )
                    }
                }
            } catch (error: RuntimeException) {
                // Refused, deleted meanwhile... The rest can still be read. For
                // the chosen folder itself, there is no rest.
                if (folder.path.isEmpty()) throw error
                unreadable += folder.path.joinToString(" / ")
            }
        }
        return mapOf("notes" to notes, "unreadable" to unreadable)
    }

    private fun forEachChild(
        tree: Uri,
        folderId: String,
        number: Int,
        action: (id: String, name: String, isFolder: Boolean, size: Long?) -> Unit,
    ) {
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, folderId)
        val columns = arrayOf(
            Document.COLUMN_DOCUMENT_ID,
            Document.COLUMN_DISPLAY_NAME,
            Document.COLUMN_MIME_TYPE,
            Document.COLUMN_SIZE,
        )
        repeat(MAX_TRIES) {
            if (exploration.get() != number) throw StopException("cancelled")
            val cursor = activity.contentResolver.query(children, columns, null, null, null)
                ?: throw IllegalStateException("No answer")
            cursor.use {
                // A cloud app first gives what it already knows, and says that it
                // is still loading the rest.
                if (it.extras?.getBoolean(DocumentsContract.EXTRA_LOADING) != true) {
                    while (it.moveToNext()) {
                        if (exploration.get() != number) throw StopException("cancelled")
                        val id = it.getString(0) ?: continue
                        val name = it.getString(1)?.trim()
                        if (name.isNullOrEmpty()) continue
                        action(
                            id,
                            name,
                            it.getString(2) == Document.MIME_TYPE_DIR,
                            if (it.isNull(3)) null else it.getLong(3),
                        )
                    }
                    return
                }
            }
            Thread.sleep(RETRY_DELAY_MS)
        }
        throw IllegalStateException("Still loading")
    }

    /** The file, or its first [maxBytes] bytes if it is larger. */
    private fun read(tree: Uri, id: String, maxBytes: Int): ByteArray {
        val file = DocumentsContract.buildDocumentUriUsingTree(tree, id)
        val stream = activity.contentResolver.openInputStream(file)
            ?: throw IllegalStateException("No answer")
        return stream.use {
            val bytes = ByteArrayOutputStream()
            val buffer = ByteArray(16 * 1024)
            while (bytes.size() < maxBytes) {
                val count = it.read(buffer, 0, minOf(buffer.size, maxBytes - bytes.size()))
                if (count == -1) break
                bytes.write(buffer, 0, count)
            }
            bytes.toByteArray()
        }
    }

    private companion object {
        const val CHANNEL = "com.cloudmountain.bigbrain/notes"

        /** Any number that MainActivity and the plugins do not use. */
        const val REQUEST = 7302
        const val MAX_FOLDERS = 5000

        /** 10 seconds in all for one folder of a cloud app. */
        const val MAX_TRIES = 20
        const val RETRY_DELAY_MS = 500L
    }
}
