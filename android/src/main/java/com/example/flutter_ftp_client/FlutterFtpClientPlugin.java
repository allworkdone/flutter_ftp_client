// android/src/main/java/com/example/flutter_ftp_client/FlutterFtpClientPlugin.java
package com.example.flutter_ftp_client;

import android.os.Handler;
import android.os.Looper;
import androidx.annotation.NonNull;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;

import org.apache.commons.net.ftp.FTP;
import org.apache.commons.net.ftp.FTPClient;
import org.apache.commons.net.ftp.FTPFile;
import org.apache.commons.net.ftp.FTPSClient;
import org.apache.commons.net.ftp.FTPReply;
import org.apache.commons.net.io.CopyStreamEvent;
import org.apache.commons.net.io.CopyStreamListener;

import java.io.*;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class FlutterFtpClientPlugin implements FlutterPlugin, MethodCallHandler, EventChannel.StreamHandler {
    private MethodChannel channel;
    private EventChannel eventChannel;
    private EventChannel.EventSink eventSink;
    private FTPClient ftpClient;
    private ExecutorService executorService;
    private Handler mainHandler;

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding flutterPluginBinding) {
        channel = new MethodChannel(flutterPluginBinding.getBinaryMessenger(), "flutter_ftp_client");
        channel.setMethodCallHandler(this);
        
        eventChannel = new EventChannel(flutterPluginBinding.getBinaryMessenger(), "flutter_ftp_client/events");
        eventChannel.setStreamHandler(this);
        
        executorService = Executors.newCachedThreadPool();
        mainHandler = new Handler(Looper.getMainLooper());
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull Result result) {
        executorService.execute(() -> {
            try {
                switch (call.method) {
                    case "connect":
                        handleConnect(call, result);
                        break;
                    case "disconnect":
                        handleDisconnect(result);
                        break;
                    case "isConnected":
                        handleIsConnected(result);
                        break;
                    case "uploadFile":
                        handleUploadFile(call, result);
                        break;
                    case "uploadBytes":
                        handleUploadBytes(call, result);
                        break;
                    case "downloadFile":
                        handleDownloadFile(call, result);
                        break;
                    case "downloadBytes":
                        handleDownloadBytes(call, result);
                        break;
                    case "deleteFile":
                        handleDeleteFile(call, result);
                        break;
                    case "renameFile":
                        handleRenameFile(call, result);
                        break;
                    case "listDirectory":
                        handleListDirectory(call, result);
                        break;
                    case "createDirectory":
                        handleCreateDirectory(call, result);
                        break;
                    case "deleteDirectory":
                        handleDeleteDirectory(call, result);
                        break;
                    case "changeDirectory":
                        handleChangeDirectory(call, result);
                        break;
                    case "getCurrentDirectory":
                        handleGetCurrentDirectory(result);
                        break;
                    case "getFileSize":
                        handleGetFileSize(call, result);
                        break;
                    case "fileExists":
                        handleFileExists(call, result);
                        break;
                    default:
                        mainHandler.post(() -> result.notImplemented());
                }
            } catch (Exception e) {
                mainHandler.post(() -> result.error("FTP_ERROR", e.getMessage(), null));
                sendEvent("error", e.getMessage(), null, null);
            }
        });
    }

    private void handleConnect(MethodCall call, Result result) {
        try {
            String host = call.argument("host");
            Integer port = call.argument("port");
            String username = call.argument("username");
            String password = call.argument("password");
            Boolean isSecure = call.argument("isSecure");
            Boolean passive = call.argument("passive");
            Integer timeout = call.argument("timeout");

            if (ftpClient != null && ftpClient.isConnected()) {
                ftpClient.disconnect();
            }

            if (isSecure != null && isSecure) {
                ftpClient = new FTPSClient();
            } else {
                ftpClient = new FTPClient();
            }

            if (timeout != null) {
                ftpClient.setConnectTimeout(timeout);
                ftpClient.setDefaultTimeout(timeout);
            }

            ftpClient.connect(host, port != null ? port : 21);

            int reply = ftpClient.getReplyCode();
            if (!FTPReply.isPositiveCompletion(reply)) {
                ftpClient.disconnect();
                throw new Exception("FTP server refused connection.");
            }

            boolean loginSuccess = ftpClient.login(username, password);
            if (!loginSuccess) {
                ftpClient.disconnect();
                throw new Exception("FTP login failed.");
            }

            ftpClient.setFileType(FTP.BINARY_FILE_TYPE);
            
            if (passive != null && passive) {
                ftpClient.enterLocalPassiveMode();
            } else {
                ftpClient.enterLocalActiveMode();
            }

            mainHandler.post(() -> result.success(true));
            sendEvent("connected", "Connected to FTP server", null, null);

        } catch (Exception e) {
            mainHandler.post(() -> result.success(false));
            sendEvent("error", "Connection failed: " + e.getMessage(), null, null);
        }
    }

    private void handleDisconnect(Result result) {
        try {
            if (ftpClient != null && ftpClient.isConnected()) {
                ftpClient.logout();
                ftpClient.disconnect();
            }
            mainHandler.post(() -> result.success(true));
            sendEvent("disconnected", "Disconnected from FTP server", null, null);
        } catch (Exception e) {
            mainHandler.post(() -> result.success(false));
        }
    }

    private void handleIsConnected(Result result) {
        boolean connected = ftpClient != null && ftpClient.isConnected();
        mainHandler.post(() -> result.success(connected));
    }

    private void handleUploadFile(MethodCall call, Result result) {
        try {
            String localPath = call.argument("localPath");
            String remotePath = call.argument("remotePath");

            File localFile = new File(localPath);
            if (!localFile.exists()) {
                throw new Exception("Local file does not exist: " + localPath);
            }

            FileInputStream inputStream = new FileInputStream(localFile);
            
            // Set up progress tracking
            long fileSize = localFile.length();
            CopyStreamListener listener = new CopyStreamListener() {
                @Override
                public void bytesTransferred(CopyStreamEvent event) {
                    double progress = (double) event.getBytesTransferred() / fileSize * 100.0;
                    sendEvent("uploadProgress", "Upload progress: " + progress + "%", progress, null);
                }

                @Override
                public void bytesTransferred(long totalBytesTransferred, int bytesTransferred, long streamSize) {
                    double progress = streamSize > 0 ? (double) totalBytesTransferred / streamSize * 100.0 : 0.0;
                    sendEvent("uploadProgress", "Upload progress: " + progress + "%", progress, null);
                }
            };

            ftpClient.setCopyStreamListener(listener);
            boolean success = ftpClient.storeFile(remotePath, inputStream);
            ftpClient.setCopyStreamListener(null); // Remove listener after transfer
            
            inputStream.close();

            mainHandler.post(() -> result.success(success));
            if (success) {
                sendEvent("uploadCompleted", "Upload completed: " + remotePath, 100.0, null);
            } else {
                sendEvent("error", "Upload failed: " + remotePath, null);
            }

        } catch (Exception e) {
            mainHandler.post(() -> result.success(false));
            sendEvent("error", "Upload failed: " + e.getMessage(), null, null);
        }
    }

    private void handleUploadBytes(MethodCall call, Result result) {
        try {
            byte[] bytes = call.argument("bytes");
            String remotePath = call.argument("remotePath");

            ByteArrayInputStream inputStream = new ByteArrayInputStream(bytes);
            
            // Set up progress tracking
            long fileSize = bytes.length;
            CopyStreamListener listener = new CopyStreamListener() {
                @Override
                public void bytesTransferred(CopyStreamEvent event) {
                    double progress = (double) event.getBytesTransferred() / fileSize * 100.0;
                    sendEvent("uploadProgress", "Upload progress: " + progress + "%", progress, null);
                }

                @Override
                public void bytesTransferred(long totalBytesTransferred, int bytesTransferred, long streamSize) {
                    double progress = streamSize > 0 ? (double) totalBytesTransferred / streamSize * 100.0 : 0.0;
                    sendEvent("uploadProgress", "Upload progress: " + progress + "%", progress, null);
                }
            };

            ftpClient.setCopyStreamListener(listener);
            boolean success = ftpClient.storeFile(remotePath, inputStream);
            ftpClient.setCopyStreamListener(null); // Remove listener after transfer
            inputStream.close();

            mainHandler.post(() -> result.success(success));
            if (success) {
                sendEvent("uploadCompleted", "Upload completed: " + remotePath, 100.0, null);
            } else {
                sendEvent("error", "Upload failed: " + remotePath, null);
            }

        } catch (Exception e) {
            mainHandler.post(() -> result.success(false));
            sendEvent("error", "Upload failed: " + e.getMessage(), null, null);
        }
    }

    private void handleDownloadFile(MethodCall call, Result result) {
        try {
            String remotePath = call.argument("remotePath");
            String localPath = call.argument("localPath");

            // Get the file size for progress tracking
            FTPFile[] files = ftpClient.listFiles(remotePath);
            long fileSize = files.length > 0 ? files[0].getSize() : 0;

            FileOutputStream outputStream = new FileOutputStream(localPath);
            
            // Set up progress tracking
            CopyStreamListener listener = new CopyStreamListener() {
                @Override
                public void bytesTransferred(CopyStreamEvent event) {
                    if (fileSize > 0) {
                        double progress = (double) event.getBytesTransferred() / fileSize * 100.0;
                        sendEvent("downloadProgress", "Download progress: " + progress + "%", progress, null);
                    }
                }

                @Override
                public void bytesTransferred(long totalBytesTransferred, int bytesTransferred, long streamSize) {
                    if (streamSize > 0) {
                        double progress = (double) totalBytesTransferred / streamSize * 100.0;
                        sendEvent("downloadProgress", "Download progress: " + progress + "%", progress, null);
                    }
                }
            };

            ftpClient.setCopyStreamListener(listener);
            boolean success = ftpClient.retrieveFile(remotePath, outputStream);
            ftpClient.setCopyStreamListener(null); // Remove listener after transfer
            outputStream.close();

            mainHandler.post(() -> result.success(success));
            if (success) {
                sendEvent("downloadCompleted", "Download completed: " + remotePath, 100.0, null);
            } else {
                sendEvent("error", "Download failed: " + remotePath, null, null);
            }

        } catch (Exception e) {
            mainHandler.post(() -> result.success(false));
            sendEvent("error", "Download failed: " + e.getMessage(), null, null);
        }
    }

    private void handleDownloadBytes(MethodCall call, Result result) {
        try {
            String remotePath = call.argument("remotePath");

            // Get the file size for progress tracking
            FTPFile[] files = ftpClient.listFiles(remotePath);
            long fileSize = files.length > 0 ? files[0].getSize() : 0;

            ByteArrayOutputStream outputStream = new ByteArrayOutputStream();
            
            // Set up progress tracking
            CopyStreamListener listener = new CopyStreamListener() {
                @Override
                public void bytesTransferred(CopyStreamEvent event) {
                    if (fileSize > 0) {
                        double progress = (double) event.getBytesTransferred() / fileSize * 100.0;
                        sendEvent("downloadProgress", "Download progress: " + progress + "%", progress, null);
                    }
                }

                @Override
                public void bytesTransferred(long totalBytesTransferred, int bytesTransferred, long streamSize) {
                    if (streamSize > 0) {
                        double progress = (double) totalBytesTransferred / streamSize * 100.0;
                        sendEvent("downloadProgress", "Download progress: " + progress + "%", progress, null);
                    }
                }
            };

            ftpClient.setCopyStreamListener(listener);
            boolean success = ftpClient.retrieveFile(remotePath, outputStream);
            ftpClient.setCopyStreamListener(null); // Remove listener after transfer
            
            if (success) {
                byte[] bytes = outputStream.toByteArray();
                mainHandler.post(() -> result.success(bytes));
                sendEvent("downloadCompleted", "Download completed: " + remotePath, 100.0, null);
            } else {
                mainHandler.post(() -> result.success(null));
                sendEvent("error", "Download failed: " + remotePath, null);
            }
            
            outputStream.close();

        } catch (Exception e) {
            mainHandler.post(() -> result.success(null));
            sendEvent("error", "Download failed: " + e.getMessage(), null, null);
        }
    }

    private void handleDeleteFile(MethodCall call, Result result) {
        try {
            String remotePath = call.argument("remotePath");
            boolean success = ftpClient.deleteFile(remotePath);
            mainHandler.post(() -> result.success(success));
        } catch (Exception e) {
            mainHandler.post(() -> result.success(false));
        }
    }

    private void handleRenameFile(MethodCall call, Result result) {
        try {
            String oldPath = call.argument("oldPath");
            String newPath = call.argument("newPath");
            boolean success = ftpClient.rename(oldPath, newPath);
            mainHandler.post(() -> result.success(success));
        } catch (Exception e) {
            mainHandler.post(() -> result.success(false));
        }
    }

    private void handleListDirectory(MethodCall call, Result result) {
        try {
            String path = call.argument("path");
            if (path == null || path.isEmpty()) {
                path = ".";
            }

            FTPFile[] files = ftpClient.listFiles(path);
            List<Map<String, Object>> fileList = new ArrayList<>();

            for (FTPFile file : files) {
                Map<String, Object> fileMap = new HashMap<>();
                fileMap.put("name", file.getName());
                fileMap.put("path", path + "/" + file.getName());
                fileMap.put("isDirectory", file.isDirectory());
                fileMap.put("size", file.getSize());
                fileMap.put("modifiedTime", file.getTimestamp() != null ? 
                    file.getTimestamp().getTimeInMillis() : null);
                fileMap.put("permissions", file.getRawListing());
                fileMap.put("owner", file.getUser());
                fileMap.put("group", file.getGroup());
                fileList.add(fileMap);
            }

            mainHandler.post(() -> result.success(fileList));

        } catch (Exception e) {
            mainHandler.post(() -> result.error("LIST_ERROR", e.getMessage(), null));
        }
    }

    private void handleCreateDirectory(MethodCall call, Result result) {
        try {
            String path = call.argument("path");
            boolean success = ftpClient.makeDirectory(path);
            mainHandler.post(() -> result.success(success));
        } catch (Exception e) {
            mainHandler.post(() -> result.success(false));
        }
    }

    private void handleDeleteDirectory(MethodCall call, Result result) {
        try {
            String path = call.argument("path");
            boolean success = ftpClient.removeDirectory(path);
            mainHandler.post(() -> result.success(success));
        } catch (Exception e) {
            mainHandler.post(() -> result.success(false));
        }
    }

    private void handleChangeDirectory(MethodCall call, Result result) {
        try {
            String path = call.argument("path");
            boolean success = ftpClient.changeWorkingDirectory(path);
            mainHandler.post(() -> result.success(success));
        } catch (Exception e) {
            mainHandler.post(() -> result.success(false));
        }
    }

    private void handleGetCurrentDirectory(Result result) {
        try {
            String currentDir = ftpClient.printWorkingDirectory();
            mainHandler.post(() -> result.success(currentDir));
        } catch (Exception e) {
            mainHandler.post(() -> result.success(null));
        }
    }

    private void handleGetFileSize(MethodCall call, Result result) {
        try {
            String remotePath = call.argument("remotePath");
            FTPFile[] files = ftpClient.listFiles(remotePath);
            if (files.length > 0) {
                long size = files[0].getSize();
                mainHandler.post(() -> result.success((int) size));
            } else {
                mainHandler.post(() -> result.success(null));
            }
        } catch (Exception e) {
            mainHandler.post(() -> result.success(null));
        }
    }

    private void handleFileExists(MethodCall call, Result result) {
        try {
            String remotePath = call.argument("remotePath");
            FTPFile[] files = ftpClient.listFiles(remotePath);
            boolean exists = files.length > 0;
            mainHandler.post(() -> result.success(exists));
        } catch (Exception e) {
            mainHandler.post(() -> result.success(false));
        }
    }

    private void sendEvent(String type, String message, Double progress, Map<String, Object> data) {
        if (eventSink != null) {
            Map<String, Object> event = new HashMap<>();
            event.put("type", type);
            event.put("message", message);
            event.put("progress", progress);
            event.put("data", data);
            
            mainHandler.post(() -> eventSink.success(event));
        }
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        eventChannel.setStreamHandler(null);
        if (executorService != null) {
            executorService.shutdown();
        }
        if (ftpClient != null && ftpClient.isConnected()) {
            try {
                ftpClient.disconnect();
            } catch (Exception e) {
                // Ignore
            }
        }
    }

    @Override
    public void onListen(Object arguments, EventChannel.EventSink events) {
        this.eventSink = events;
    }

    @Override
    public void onCancel(Object arguments) {
        this.eventSink = null;
    }
}
