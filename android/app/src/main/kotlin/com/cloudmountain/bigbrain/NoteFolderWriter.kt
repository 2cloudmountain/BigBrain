package com.cloudmountain.bigbrain

import android.content.ContentResolver
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import java.io.IOException

/**
 * Creates folders and notes in the folder chosen by the user.
 *
 * It never replaces anything: if a name is already used, Android gives another
 * one to the new file. The Dart side is note_writer.dart.
 */
class NoteFolderWriter(private val resolver: ContentResolver) {
    /** [code] tells Dart what happened. */
    class WriteException(val code: String, cause: Throwable) : Exception(cause)

    /** Creates [name] in [folder] (null: the chosen folder). */
    fun createFolder(tree: Uri, folder: String?, name: String): Map<String, String> =
        explainErrors {
            val created = create(tree, folder, Document.MIME_TYPE_DIR, name)
            mapOf(
                "id" to DocumentsContract.getDocumentId(created),
                // Without its id, Dart could not delete the folder: a name that
                // cannot be read is not an error.
                "name" to (runCatching { nameOf(created) }.getOrNull() ?: name),
            )
        }

    fun createNote(tree: Uri, folder: String?, name: String, bytes: ByteArray) =
        explainErrors {
            val note = create(tree, folder, MARKDOWN, name)
            val file = resolver.openFileDescriptor(note, "w")
                ?: throw IOException("No answer")
            ParcelFileDescriptor.AutoCloseOutputStream(file).use {
                it.write(bytes)
                sync(file)
            }
        }

    /** Waits for the storage: closing the file would hide a late error. */
    private fun sync(file: ParcelFileDescriptor) {
        try {
            Os.fsync(file.fileDescriptor)
        } catch (error: ErrnoException) {
            // A cloud app can give a pipe, which has nothing to wait for.
            if (error.errno != OsConstants.EINVAL) throw error
        }
    }

    /** Only for a folder made by [createFolder], never for the chosen one. */
    fun deleteFolder(tree: Uri, folder: String) = explainErrors {
        val uri = DocumentsContract.buildDocumentUriUsingTree(tree, folder)
        if (!DocumentsContract.deleteDocument(resolver, uri)) {
            throw IOException("Not deleted")
        }
    }

    private fun create(tree: Uri, folder: String?, type: String, name: String): Uri {
        val parent = DocumentsContract.buildDocumentUriUsingTree(
            tree,
            folder ?: DocumentsContract.getTreeDocumentId(tree),
        )
        return DocumentsContract.createDocument(resolver, parent, type, name)
            ?: throw IOException("Not created")
    }

    private fun nameOf(document: Uri): String? =
        resolver
            .query(document, arrayOf(Document.COLUMN_DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null }

    private fun <T> explainErrors(work: () -> T): T =
        try {
            work()
        } catch (error: SecurityException) {
            throw WriteException("refused", error)
        } catch (error: Exception) {
            val isFull = generateSequence<Throwable>(error) { it.cause }
                .any(::saysNoSpace)
            throw WriteException(if (isFull) "noSpace" else "native", error)
        }

    /** Android often gives the reason in the message only. */
    private fun saysNoSpace(error: Throwable): Boolean {
        val message = error.message.orEmpty()
        return (error is ErrnoException && error.errno == OsConstants.ENOSPC) ||
            "ENOSPC" in message ||
            "No space left" in message
    }

    private companion object {
        const val MARKDOWN = "text/markdown"
    }
}
