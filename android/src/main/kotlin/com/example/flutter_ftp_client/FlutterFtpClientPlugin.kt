// android/src/main/kotlin/com/example/flutter_ftp_client/FlutterFtpClientPlugin.kt
package com.example.flutter_ftp_client

import android.os.Handler
import android.os.Looper
import androidx.annotation.NonNull
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

import org.apache.commons.net.ftp.FTP
import org.apache.commons.net.ftp.FTPClient
import org.apache.commons.net.ftp.FTPFile
import org.apache.commons.net.ftp.FTPSClient
import org.apache.commons.net.ftp.FTPReply
import org.apache.commons.net.io.CopyStreamEvent
import org.apache.commons.net.io.CopyStreamListener

import java.io.*
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class FlutterFtpClientPlugin : FlutterPlugin, MethodCallHandler, EventChannel.StreamHandler {
    private var channel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null
    private var ftpClient: FTPClient? = null
    private var executorService: ExecutorService? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(@NonNull flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, "flutter_ftp_client")
        channel?.setMethodCallHandler(this)
        
        eventChannel = EventChannel(flutterPluginBinding.binaryMessenger, "flutter_ftp_client/events")
        eventChannel?.setStreamHandler(this)
        
        executorService = Executors.newCachedThreadPool()
    }

    override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
        executorService?.execute {
            try {
                when (call.method) {
                    "connect" -> handleConnect(call, result)
                    "disconnect" -> handleDisconnect(result)
                    "isConnected" -> handleIsConnected(result)
                    "uploadFile" -> handleUploadFile(call, result)
                    "uploadBytes" -> handleUploadBytes(call, result)
                    "downloadFile" -> handleDownloadFile(call, result)
                    "downloadBytes" -> handleDownloadBytes(call, result)
                    "deleteFile" -> handleDeleteFile(call, result)
                    "renameFile" -> handleRenameFile(call, result)
                    "listDirectory" -> handleListDirectory(call, result)
                    "createDirectory" -> handleCreateDirectory(call, result)
                    "deleteDirectory" -> handleDeleteDirectory(call, result)
                    "changeDirectory" -> handleChangeDirectory(call, result)
                    "getCurrentDirectory" -> handleGetCurrentDirectory(result)
                    "getFileSize" -> handleGetFileSize(call, result)
                    "fileExists" -> handleFileExists(call, result)
                    else -> mainHandler.post { result.notImplemented() }
                }
            } catch (e: Exception) {
                mainHandler.post { result.error("FTP_ERROR", e.message, null) }
                sendEvent("error", e.message ?: "Unknown error", null, null)
            }
        }
    }

    private fun handleConnect(call: MethodCall, result: Result) {
        try {
            val host: String? = call.argument("host")
            val port: Int? = call.argument("port")
            val username: String? = call.argument("username")
            val password: String? = call.argument("password")
            val isSecure: Boolean? = call.argument("isSecure")
            val passive: Boolean? = call.argument("passive")
            val timeout: Int? = call.argument("timeout")

            ftpClient?.takeIf { it.isConnected }?.disconnect()

            ftpClient = if (isSecure == true) {
                FTPSClient()
            } else {
                FTPClient()
            }

            timeout?.let {
                ftpClient?.connectTimeout = it
                ftpClient?.defaultTimeout = it
            }

            ftpClient?.connect(host, port ?: 21)

            val reply = ftpClient?.replyCode ?: 0
            if (!FTPReply.isPositiveCompletion(reply)) {
                ftpClient?.disconnect()
                throw Exception("FTP server refused connection.")
            }

            val loginSuccess = ftpClient?.login(username, password) ?: false
            if (!loginSuccess) {
                ftpClient?.disconnect()
                throw Exception("FTP login failed.")
            }

            ftpClient?.setFileType(FTP.BINARY_FILE_TYPE)
            
            if (passive == true) {
                ftpClient?.enterLocalPassiveMode()
            } else {
                ftpClient?.enterLocalActiveMode()
            }

            mainHandler.post { result.success(true) }
            sendEvent("connected", "Connected to FTP server", null, null)

        } catch (e: Exception) {
            mainHandler.post { result.success(false) }
            sendEvent("error", "Connection failed: ${e.message}", null, null)
        }
    }

    private fun handleDisconnect(result: Result) {
        try {
            ftpClient?.takeIf { it.isConnected }?.let {
                it.logout()
                it.disconnect()
            }
            mainHandler.post { result.success(true) }
            sendEvent("disconnected", "Disconnected from FTP server", null, null)
        } catch (e: Exception) {
            mainHandler.post { result.success(false) }
        }
    }

    private fun handleIsConnected(result: Result) {
        val connected = ftpClient?.isConnected ?: false
        mainHandler.post { result.success(connected) }
    }

    private fun handleUploadFile(call: MethodCall, result: Result) {
        try {
            val localPath: String? = call.argument("localPath")
            val remotePath: String? = call.argument("remotePath")

            val localFile = File(localPath)
            if (!localFile.exists()) {
                throw Exception("Local file does not exist: $localPath")
            }

            FileInputStream(localFile).use { inputStream ->
                // Set up progress tracking
                val fileSize = localFile.length()
                val listener = object : CopyStreamListener {
                    override fun bytesTransferred(event: CopyStreamEvent) {
                        val progress = if (fileSize > 0) (event.bytesTransferred.toDouble() / fileSize * 100.0) else 0.0
                        sendEvent("uploadProgress", "Upload progress: ${progress}%", progress, null)
                    }

                    override fun bytesTransferred(totalBytesTransferred: Long, bytesTransferred: Int, streamSize: Long) {
                        val progress = if (streamSize > 0) (totalBytesTransferred.toDouble() / streamSize * 100.0) else 0.0
                        sendEvent("uploadProgress", "Upload progress: ${progress}%", progress, null)
                    }
                }

                ftpClient?.setCopyStreamListener(listener)
                val success = ftpClient?.storeFile(remotePath, inputStream) ?: false
                ftpClient?.setCopyStreamListener(null) // Remove listener after transfer

                mainHandler.post { result.success(success) }
                if (success) {
                    sendEvent("uploadCompleted", "Upload completed: $remotePath", 100.0, null)
                } else {
                    sendEvent("error", "Upload failed: $remotePath", null, null)
                }
            }

        } catch (e: Exception) {
            mainHandler.post { result.success(false) }
            sendEvent("error", "Upload failed: ${e.message}", null, null)
        }
    }

    private fun handleUploadBytes(call: MethodCall, result: Result) {
        try {
            val bytes: ByteArray? = call.argument("bytes")
            val remotePath: String? = call.argument("remotePath")

            ByteArrayInputStream(bytes).use { inputStream ->
                // Set up progress tracking
                val fileSize = bytes?.size?.toLong() ?: 0
                val listener = object : CopyStreamListener {
                    override fun bytesTransferred(event: CopyStreamEvent) {
                        val progress = if (fileSize > 0) (event.bytesTransferred.toDouble() / fileSize * 100.0) else 0.0
                        sendEvent("uploadProgress", "Upload progress: ${progress}%", progress, null)
                    }

                    override fun bytesTransferred(totalBytesTransferred: Long, bytesTransferred: Int, streamSize: Long) {
                        val progress = if (streamSize > 0) (totalBytesTransferred.toDouble() / streamSize * 100.0) else 0.0
                        sendEvent("uploadProgress", "Upload progress: ${progress}%", progress, null)
                    }
                }

                ftpClient?.setCopyStreamListener(listener)
                val success = ftpClient?.storeFile(remotePath, inputStream) ?: false
                ftpClient?.setCopyStreamListener(null) // Remove listener after transfer

                mainHandler.post { result.success(success) }
                if (success) {
                    sendEvent("uploadCompleted", "Upload completed: $remotePath", 100.0, null)
                } else {
                    sendEvent("error", "Upload failed: $remotePath", null, null)
                }
            }

        } catch (e: Exception) {
            mainHandler.post { result.success(false) }
            sendEvent("error", "Upload failed: ${e.message}", null, null)
        }
    }

    private fun handleDownloadFile(call: MethodCall, result: Result) {
        try {
            val remotePath: String? = call.argument("remotePath")
            val localPath: String? = call.argument("localPath")

            // Get the file size for progress tracking
            val files = ftpClient?.listFiles(remotePath) ?: emptyArray()
            val fileSize = if (files.isNotEmpty()) files[0].size else 0L

            FileOutputStream(localPath).use { outputStream ->
                // Set up progress tracking
                val listener = object : CopyStreamListener {
                    override fun bytesTransferred(event: CopyStreamEvent) {
                        if (fileSize > 0) {
                            val progress = (event.bytesTransferred.toDouble() / fileSize * 100.0)
                            sendEvent("downloadProgress", "Download progress: ${progress}%", progress, null)
                        }
                    }

                    override fun bytesTransferred(totalBytesTransferred: Long, bytesTransferred: Int, streamSize: Long) {
                        if (streamSize > 0) {
                            val progress = (totalBytesTransferred.toDouble() / streamSize * 100.0)
                            sendEvent("downloadProgress", "Download progress: ${progress}%", progress, null)
                        }
                    }
                }

                ftpClient?.setCopyStreamListener(listener)
                val success = ftpClient?.retrieveFile(remotePath, outputStream) ?: false
                ftpClient?.setCopyStreamListener(null) // Remove listener after transfer

                mainHandler.post { result.success(success) }
                if (success) {
                    sendEvent("downloadCompleted", "Download completed: $remotePath", 100.0, null)
                } else {
                    sendEvent("error", "Download failed: $remotePath", null, null)
                }
            }

        } catch (e: Exception) {
            mainHandler.post { result.success(false) }
            sendEvent("error", "Download failed: ${e.message}", null, null)
        }
    }

    private fun handleDownloadBytes(call: MethodCall, result: Result) {
        try {
            val remotePath: String? = call.argument("remotePath")

            // Get the file size for progress tracking
            val files = ftpClient?.listFiles(remotePath) ?: emptyArray()
            val fileSize = if (files.isNotEmpty()) files[0].size else 0L

            ByteArrayOutputStream().use { outputStream ->
                // Set up progress tracking
                val listener = object : CopyStreamListener {
                    override fun bytesTransferred(event: CopyStreamEvent) {
                        if (fileSize > 0) {
                            val progress = (event.bytesTransferred.toDouble() / fileSize * 100.0)
                            sendEvent("downloadProgress", "Download progress: ${progress}%", progress, null)
                        }
                    }

                    override fun bytesTransferred(totalBytesTransferred: Long, bytesTransferred: Int, streamSize: Long) {
                        if (streamSize > 0) {
                            val progress = (totalBytesTransferred.toDouble() / streamSize * 100.0)
                            sendEvent("downloadProgress", "Download progress: ${progress}%", progress, null)
                        }
                    }
                }

                ftpClient?.setCopyStreamListener(listener)
                val success = ftpClient?.retrieveFile(remotePath, outputStream) ?: false
                ftpClient?.setCopyStreamListener(null) // Remove listener after transfer
                
                if (success) {
                    val bytes = outputStream.toByteArray()
                    mainHandler.post { result.success(bytes) }
                    sendEvent("downloadCompleted", "Download completed: $remotePath", 100.0, null)
                } else {
                    mainHandler.post { result.success(null) }
                    sendEvent("error", "Download failed: $remotePath", null, null)
                }
            }

        } catch (e: Exception) {
            mainHandler.post { result.success(null) }
            sendEvent("error", "Download failed: ${e.message}", null, null)
        }
    }

    private fun handleDeleteFile(call: MethodCall, result: Result) {
        try {
            val remotePath: String? = call.argument("remotePath")
            val success = ftpClient?.deleteFile(remotePath) ?: false
            mainHandler.post { result.success(success) }
        } catch (e: Exception) {
            mainHandler.post { result.success(false) }
        }
    }

    private fun handleRenameFile(call: MethodCall, result: Result) {
        try {
            val oldPath: String? = call.argument("oldPath")
            val newPath: String? = call.argument("newPath")
            val success = ftpClient?.rename(oldPath, newPath) ?: false
            mainHandler.post { result.success(success) }
        } catch (e: Exception) {
            mainHandler.post { result.success(false) }
        }
    }

    private fun handleListDirectory(call: MethodCall, result: Result) {
        try {
            val path: String = call.argument("path") ?: "."

            val files = ftpClient?.listFiles(path) ?: emptyArray()
            val fileList = files.map { file ->
                mapOf(
                    "name" to file.name,
                    "path" to "$path/${file.name}",
                    "isDirectory" to file.isDirectory,
                    "size" to file.size,
                    "modifiedTime" to file.timestamp?.timeInMillis,
                    "permissions" to file.rawListing,
                    "owner" to file.user,
                    "group" to file.group
                )
            }

            mainHandler.post { result.success(fileList) }

        } catch (e: Exception) {
            mainHandler.post { result.error("LIST_ERROR", e.message, null) }
        }
    }

    private fun handleCreateDirectory(call: MethodCall, result: Result) {
        try {
            val path: String? = call.argument("path")
            val success = ftpClient?.makeDirectory(path) ?: false
            mainHandler.post { result.success(success) }
        } catch (e: Exception) {
            mainHandler.post { result.success(false) }
        }
    }

    private fun handleDeleteDirectory(call: MethodCall, result: Result) {
        try {
            val path: String? = call.argument("path")
            val success = ftpClient?.removeDirectory(path) ?: false
            mainHandler.post { result.success(success) }
        } catch (e: Exception) {
            mainHandler.post { result.success(false) }
        }
    }

    private fun handleChangeDirectory(call: MethodCall, result: Result) {
        try {
            val path: String? = call.argument("path")
            val success = ftpClient?.changeWorkingDirectory(path) ?: false
            mainHandler.post { result.success(success) }
        } catch (e: Exception) {
            mainHandler.post { result.success(false) }
        }
    }

    private fun handleGetCurrentDirectory(result: Result) {
        try {
            val currentDir = ftpClient?.printWorkingDirectory()
            mainHandler.post { result.success(currentDir) }
        } catch (e: Exception) {
            mainHandler.post { result.success(null) }
        }
    }

    private fun handleGetFileSize(call: MethodCall, result: Result) {
        try {
            val remotePath: String? = call.argument("remotePath")
            val files = ftpClient?.listFiles(remotePath) ?: emptyArray()
            if (files.isNotEmpty()) {
                val size = files[0].size.toInt()
                mainHandler.post { result.success(size) }
            } else {
                mainHandler.post { result.success(null) }
            }
        } catch (e: Exception) {
            mainHandler.post { result.success(null) }
        }
    }

    private fun handleFileExists(call: MethodCall, result: Result) {
        try {
            val remotePath: String? = call.argument("remotePath")
            val files = ftpClient?.listFiles(remotePath) ?: emptyArray()
            val exists = files.isNotEmpty()
            mainHandler.post { result.success(exists) }
        } catch (e: Exception) {
            mainHandler.post { result.success(false) }
        }
    }

    private fun sendEvent(type: String, message: String?, progress: Double?, data: Map<String, Any?>?) {
        eventSink?.let { sink ->
            val event = mapOf(
                "type" to type,
                "message" to message,
                "progress" to progress,
                "data" to data
            )
            
            mainHandler.post { sink.success(event) }
        }
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        executorService?.shutdown()
        ftpClient?.takeIf { it.isConnected }?.let {
            try {
                it.disconnect()
            } catch (e: Exception) {
                // Ignore
            }
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        this.eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        this.eventSink = null
    }
}
