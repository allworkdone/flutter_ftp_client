// lib/flutter_ftp_client.dart
library flutter_ftp_client;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_ftp_client/src/ftp_connection.dart';
import 'package:flutter_ftp_client/src/ftp_exceptions.dart';
import 'package:flutter_ftp_client/src/ftp_file.dart';
export 'src/ftp_connection.dart';
export 'src/ftp_exceptions.dart';
export 'src/ftp_file.dart';

class FtpClient {
  static const MethodChannel _channel = MethodChannel('flutter_ftp_client');
  static const EventChannel _eventChannel = EventChannel(
    'flutter_ftp_client/events',
  );

  static Stream<FtpEvent>? _eventStream;

  /// Connect to FTP server
  static Future<bool> connect(FtpConnection connection) async {
    try {
      final result = await _channel.invokeMethod('connect', {
        'host': connection.host,
        'port': connection.port,
        'username': connection.username,
        'password': connection.password,
        'isSecure': connection.isSecure,
        'passive': connection.passive,
        'timeout': connection.timeout,
      });
      return result == true;
    } catch (e) {
      throw FtpException('Connection failed: $e');
    }
  }

  /// Disconnect from FTP server
  static Future<bool> disconnect() async {
    try {
      final result = await _channel.invokeMethod('disconnect');
      return result == true;
    } catch (e) {
      throw FtpException('Disconnection failed: $e');
    }
  }

  /// Check if connected to FTP server
  static Future<bool> isConnected() async {
    try {
      final result = await _channel.invokeMethod('isConnected');
      return result == true;
    } catch (e) {
      return false;
    }
  }

  /// Upload file to FTP server
 static Future<bool> uploadFile({
    required String localPath,
    required String remotePath,
    Function(double progress)? onProgress,
  }) async {
    try {
      // Listen for progress events
      StreamSubscription<FtpEvent>? subscription;
      if (onProgress != null) {
        subscription = FtpClient.eventStream.listen((event) {
          if (event.type == FtpEventType.uploadProgress && event.progress != null) {
            onProgress(event.progress!);
          }
        });
      }

      final result = await _channel.invokeMethod('uploadFile', {
        'localPath': localPath,
        'remotePath': remotePath,
      });

      await subscription?.cancel();
      return result == true;
    } catch (e) {
      throw FtpException('Upload failed: $e');
    }
  }

  /// Upload file from bytes
  static Future<bool> uploadBytes({
    required Uint8List bytes,
    required String remotePath,
    Function(double progress)? onProgress,
  }) async {
    try {
      // Listen for progress events
      StreamSubscription<FtpEvent>? subscription;
      if (onProgress != null) {
        subscription = FtpClient.eventStream.listen((event) {
          if (event.type == FtpEventType.uploadProgress && event.progress != null) {
            onProgress(event.progress!);
          }
        });
      }

      final result = await _channel.invokeMethod('uploadBytes', {
        'bytes': bytes,
        'remotePath': remotePath,
      });

      await subscription?.cancel();
      return result == true;
    } catch (e) {
      throw FtpException('Upload failed: $e');
    }
  }

  /// Download file from FTP server
  static Future<bool> downloadFile({
    required String remotePath,
    required String localPath,
    Function(double progress)? onProgress,
  }) async {
    try {
      // Listen for progress events
      StreamSubscription<FtpEvent>? subscription;
      if (onProgress != null) {
        subscription = FtpClient.eventStream.listen((event) {
          if (event.type == FtpEventType.downloadProgress && event.progress != null) {
            onProgress(event.progress!);
          }
        });
      }

      final result = await _channel.invokeMethod('downloadFile', {
        'remotePath': remotePath,
        'localPath': localPath,
      });

      await subscription?.cancel();
      return result == true;
    } catch (e) {
      throw FtpException('Download failed: $e');
    }
  }

  /// Download file as bytes
  static Future<Uint8List?> downloadBytes({
    required String remotePath,
    Function(double progress)? onProgress,
  }) async {
    try {
      // Listen for progress events
      StreamSubscription<FtpEvent>? subscription;
      if (onProgress != null) {
        subscription = FtpClient.eventStream.listen((event) {
          if (event.type == FtpEventType.downloadProgress && event.progress != null) {
            onProgress(event.progress!);
          }
        });
      }

      final result = await _channel.invokeMethod('downloadBytes', {
        'remotePath': remotePath,
      });

      await subscription?.cancel();
      return result as Uint8List?;
    } catch (e) {
      throw FtpException('Download failed: $e');
    }
  }

  /// Delete file from FTP server
  static Future<bool> deleteFile(String remotePath) async {
    try {
      final result = await _channel.invokeMethod('deleteFile', {
        'remotePath': remotePath,
      });
      return result == true;
    } catch (e) {
      throw FtpException('Delete failed: $e');
    }
  }

  /// Rename/move file on FTP server
  static Future<bool> renameFile(String oldPath, String newPath) async {
    try {
      final result = await _channel.invokeMethod('renameFile', {
        'oldPath': oldPath,
        'newPath': newPath,
      });
      return result == true;
    } catch (e) {
      throw FtpException('Rename failed: $e');
    }
  }

  /// List files and directories in the given path
  static Future<List<FtpFile>> listDirectory([String? path]) async {
    try {
      final result = await _channel.invokeMethod('listDirectory', {
        'path': path ?? '',
      });

      final List<dynamic> items = result as List<dynamic>;
      return items
          .map((item) => FtpFile.fromMap(Map<String, dynamic>.from(item)))
          .toList();
    } catch (e) {
      throw FtpException('List directory failed: $e');
    }
  }

  /// Create directory on FTP server
  static Future<bool> createDirectory(String path) async {
    try {
      final result = await _channel.invokeMethod('createDirectory', {
        'path': path,
      });
      return result == true;
    } catch (e) {
      throw FtpException('Create directory failed: $e');
    }
  }

  /// Delete directory from FTP server
  static Future<bool> deleteDirectory(String path) async {
    try {
      final result = await _channel.invokeMethod('deleteDirectory', {
        'path': path,
      });
      return result == true;
    } catch (e) {
      throw FtpException('Delete directory failed: $e');
    }
  }

  /// Change current working directory
  static Future<bool> changeDirectory(String path) async {
    try {
      final result = await _channel.invokeMethod('changeDirectory', {
        'path': path,
      });
      return result == true;
    } catch (e) {
      throw FtpException('Change directory failed: $e');
    }
  }

  /// Get current working directory
  static Future<String?> getCurrentDirectory() async {
    try {
      final result = await _channel.invokeMethod('getCurrentDirectory');
      return result as String?;
    } catch (e) {
      throw FtpException('Get current directory failed: $e');
    }
  }

  /// Get file size
  static Future<int?> getFileSize(String remotePath) async {
    try {
      final result = await _channel.invokeMethod('getFileSize', {
        'remotePath': remotePath,
      });
      return result as int?;
    } catch (e) {
      throw FtpException('Get file size failed: $e');
    }
  }

  /// Check if file exists
  static Future<bool> fileExists(String remotePath) async {
    try {
      final result = await _channel.invokeMethod('fileExists', {
        'remotePath': remotePath,
      });
      return result == true;
    } catch (e) {
      return false;
    }
  }

  /// Stream events from FTP operations
  static Stream<FtpEvent> get eventStream {
    _eventStream ??= _eventChannel.receiveBroadcastStream().map(
      (event) => FtpEvent.fromMap(Map<String, dynamic>.from(event)),
    );
    return _eventStream!;
  }
}

class FtpEvent {
  final FtpEventType type;
  final String? message;
  final double? progress;
  final Map<String, dynamic>? data;

  FtpEvent({required this.type, this.message, this.progress, this.data});

  factory FtpEvent.fromMap(Map<String, dynamic> map) {
    return FtpEvent(
      type: FtpEventType.values.firstWhere(
        (e) => e.toString().split('.').last == map['type'],
        orElse: () => FtpEventType.unknown,
      ),
      message: map['message'] as String?,
      progress: map['progress'] as double?,
      data: map['data'] as Map<String, dynamic>?,
    );
  }
}

enum FtpEventType {
  connected,
  disconnected,
  uploadProgress,
  downloadProgress,
  uploadCompleted,
  downloadCompleted,
  error,
  unknown,
}
