# flutter_ftp_client

# Flutter FTP Client

A Flutter plugin for FTP operations that supports multiple platforms including Android, Windows, Web, and macOS.

## Features

- Connect to FTP servers (with optional secure FTP support)
- Upload files and byte data
- Download files and byte data
- List directory contents
- Create and delete directories
- Rename and delete files
- Get file size and check file existence
- Real-time progress reporting
- Change working directory

## Supported Platforms

- Android
- Windows
- Web
- macOS

## Installation

Add this to your package's pubspec.yaml:

```yaml
dependencies:
  flutter_ftp_client: ^0.0.1
```

## Usage

```dart
import 'package:flutter_ftp_client/flutter_ftp_client.dart';

// Connect to FTP server
bool connected = await FlutterFtpClient.connect(
  host: 'ftp.example.com',
  port: 21,
  username: 'your_username',
  password: 'your_password',
  isSecure: false, // Set to true for FTPS
  passive: true,
 timeout: 30000,
);

if (connected) {
  // Upload a file
  bool uploaded = await FlutterFtpClient.uploadFile(
    localPath: '/path/to/local/file.txt',
    remotePath: '/remote/path/file.txt',
  );

  // Download a file
  bool downloaded = await FlutterFtpClient.downloadFile(
    remotePath: '/remote/path/file.txt',
    localPath: '/path/to/local/downloaded_file.txt',
  );

  // List directory contents
  List<FtpFile> files = await FlutterFtpClient.listDirectory('/remote/path/');

  // Disconnect
  await FlutterFtpClient.disconnect();
}
```

## macOS Implementation Notes

The macOS implementation uses URLSession with FTP-specific methods to perform FTP operations. The implementation handles:

- Connection and authentication
- File uploads and downloads with progress reporting
- Directory operations
- File management operations
- Error handling and event reporting

The plugin uses standard FTP commands through the URLSession API, which provides a high-level interface for FTP operations on macOS.

## Contributing

Pull requests are welcome. For major changes, please open an issue first to discuss what you would like to change.

## License

[Your License Here]

## Getting Started

This project is a starting point for a Flutter
[plug-in package](https://flutter.dev/to/develop-plugins),
a specialized package that includes platform-specific implementation code for
Android and/or iOS.

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
