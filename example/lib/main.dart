import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter_ftp_client/flutter_ftp_client.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
 String _status = 'Not connected';
  bool _isConnected = false;
  final List<FtpFile> _files = [];
  String _currentDirectory = '/';
  String _host = '195.26.255.53';
  int _port = 21;
  String _username = 'project@ibartstech.com';
 String _password = 'project@apk123@';
  bool _isSecure = false;
  bool _passive = true;
  int _timeout = 30000;
  
  // CRUD operation variables
  String _remotePath = '';
  String _newRemotePath = '';
  String _directoryName = '';
  String _fileName = '';
  String _fileContent = '';
  StreamSubscription<FtpEvent>? _eventSubscription;
  
  final TextEditingController _hostController = TextEditingController();
  final TextEditingController _portController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _remotePathController = TextEditingController();
  final TextEditingController _newRemotePathController = TextEditingController();
  final TextEditingController _directoryNameController = TextEditingController();
  final TextEditingController _fileNameController = TextEditingController();
  final TextEditingController _fileContentController = TextEditingController();
  
  @override
  void initState() {
    super.initState();
    _hostController.text = _host;
    _portController.text = _port.toString();
    _usernameController.text = _username;
    _passwordController.text = _password;
    
    // Listen to FTP events
    _eventSubscription = FtpClient.eventStream.listen(_handleFtpEvent);
  }
  
  @override
  void dispose() {
    _eventSubscription?.cancel();
    super.dispose();
  }
  
  void _handleFtpEvent(FtpEvent event) {
    String message = '';
    switch (event.type) {
      case FtpEventType.connected:
        message = 'Connected to FTP server';
        break;
      case FtpEventType.disconnected:
        message = 'Disconnected from FTP server';
        break;
      case FtpEventType.uploadProgress:
        message = 'Upload progress: ${(event.progress ?? 0).toStringAsFixed(2)}%';
        break;
      case FtpEventType.downloadProgress:
        message = 'Download progress: ${(event.progress ?? 0).toStringAsFixed(2)}%';
        break;
      case FtpEventType.uploadCompleted:
        message = 'Upload completed';
        break;
      case FtpEventType.downloadCompleted:
        message = 'Download completed';
        break;
      case FtpEventType.error:
        message = 'Error: ${event.message}';
        break;
      case FtpEventType.unknown:
        message = 'Unknown event: ${event.message}';
        break;
    }
    
    setState(() {
      _status = message;
    });
  }

  Future<void> _connectToFTP() async {
    try {
      // Update values from controllers
      _host = _hostController.text;
      _port = int.tryParse(_portController.text) ?? 21;
      _username = _usernameController.text;
      _password = _passwordController.text;
      
      // Create an FTP connection object
      final connection = FtpConnection(
        host: _host,
        port: _port,
        username: _username,
        password: _password,
        isSecure: _isSecure,
        passive: _passive,
        timeout: _timeout,
      );

      // Attempt to connect to the FTP server
      bool connected = await FtpClient.connect(connection);

      if (connected) {
        setState(() {
          _status = 'Connected successfully!';
          _isConnected = true;
        });
        _listDirectory(); // List root directory after connecting
      } else {
        setState(() {
          _status = 'Connection failed';
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Error: $e';
      });
    }
  }

  Future<void> _disconnectFromFTP() async {
    try {
      bool disconnected = await FtpClient.disconnect();

      if (disconnected) {
        setState(() {
          _status = 'Disconnected';
          _isConnected = false;
          _files.clear();
        });
      } else {
        setState(() {
          _status = 'Disconnect failed';
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Error: $e';
      });
    }
  }

  Future<void> _listDirectory([String? path]) async {
    try {
      final files = await FtpClient.listDirectory(path);
      setState(() {
        _files.clear();
        _files.addAll(files);
        _currentDirectory = path ?? _currentDirectory;
      });
    } catch (e) {
      setState(() {
        _status = 'Error listing directory: $e';
      });
    }
  }

  Future<void> _createDirectory() async {
    if (_directoryName.isEmpty) {
      setState(() {
        _status = 'Please enter a directory name';
      });
      return;
    }
    
    try {
      final path = '$_currentDirectory/$_directoryName';
      bool success = await FtpClient.createDirectory(path);
      
      if (success) {
        setState(() {
          _status = 'Directory created successfully';
        });
        _listDirectory(_currentDirectory); // Refresh the directory list
      } else {
        setState(() {
          _status = 'Failed to create directory';
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Error creating directory: $e';
      });
    }
  }

  Future<void> _deleteDirectory() async {
    if (_remotePath.isEmpty) {
      setState(() {
        _status = 'Please enter a directory path to delete';
      });
      return;
    }
    
    try {
      bool success = await FtpClient.deleteDirectory(_remotePath);
      
      if (success) {
        setState(() {
          _status = 'Directory deleted successfully';
        });
        _listDirectory(_currentDirectory); // Refresh the directory list
      } else {
        setState(() {
          _status = 'Failed to delete directory';
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Error deleting directory: $e';
      });
    }
  }

  Future<void> _uploadFile() async {
    if (_fileName.isEmpty || _fileContent.isEmpty) {
      setState(() {
        _status = 'Please enter a file name and content';
      });
      return;
    }
    
    try {
      // Convert string content to bytes
      Uint8List bytes = utf8.encode(_fileContent);
      
      bool success = await FtpClient.uploadBytes(
        bytes: bytes,
        remotePath: '$_currentDirectory/$_fileName',
        onProgress: (progress) {
          // Progress is handled via the event stream
        },
      );
      
      if (success) {
        setState(() {
          _status = 'File uploaded successfully';
        });
        _listDirectory(_currentDirectory); // Refresh the directory list
      } else {
        setState(() {
          _status = 'Failed to upload file';
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Error uploading file: $e';
      });
    }
  }

  Future<void> _downloadFile() async {
    if (_remotePath.isEmpty) {
      setState(() {
        _status = 'Please enter a file path to download';
      });
      return;
    }
    
    try {
      Uint8List? bytes = await FtpClient.downloadBytes(
        remotePath: _remotePath,
        onProgress: (progress) {
          // Progress is handled via the event stream
        },
      );
      
      if (bytes != null) {
        String content = utf8.decode(bytes);
        setState(() {
          _status = 'File downloaded successfully';
          _fileContent = content; // Display content in the text field
        });
      } else {
        setState(() {
          _status = 'Failed to download file';
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Error downloading file: $e';
      });
    }
  }

  Future<void> _deleteFile() async {
    if (_remotePath.isEmpty) {
      setState(() {
        _status = 'Please enter a file path to delete';
      });
      return;
    }
    
    try {
      bool success = await FtpClient.deleteFile(_remotePath);
      
      if (success) {
        setState(() {
          _status = 'File deleted successfully';
        });
        _listDirectory(_currentDirectory); // Refresh the directory list
      } else {
        setState(() {
          _status = 'Failed to delete file';
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Error deleting file: $e';
      });
    }
  }

  Future<void> _renameFile() async {
    if (_remotePath.isEmpty || _newRemotePath.isEmpty) {
      setState(() {
        _status = 'Please enter both old and new file paths';
      });
      return;
    }
    
    try {
      bool success = await FtpClient.renameFile(_remotePath, _newRemotePath);
      
      if (success) {
        setState(() {
          _status = 'File renamed successfully';
        });
        _listDirectory(_currentDirectory); // Refresh the directory list
      } else {
        setState(() {
          _status = 'Failed to rename file';
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Error renaming file: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: const Text('FTP Client Plugin Example with Websocket Events'),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Connection section
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'FTP Connection',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _hostController,
                        decoration: const InputDecoration(
                          labelText: 'Host',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _portController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Port',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _usernameController,
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _passwordController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isConnected ? null : _connectToFTP,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _isConnected ? Colors.grey : Colors.green,
                              ),
                              child: const Text('Connect to FTP'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isConnected ? _disconnectFromFTP : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _isConnected ? Colors.red : Colors.grey,
                              ),
                              child: const Text('Disconnect'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // Status display
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Status',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Status: $_status',
                        style: const TextStyle(fontSize: 16),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Current Directory: $_currentDirectory',
                        style: const TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // CRUD Operations
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CRUD Operations',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      
                      // Directory operations
                      const Text(
                        'Directory Operations',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _directoryNameController,
                        onChanged: (value) => _directoryName = value,
                        decoration: const InputDecoration(
                          labelText: 'New Directory Name',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isConnected ? _createDirectory : null,
                              child: const Text('Create Directory'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isConnected ? _deleteDirectory : null,
                              child: const Text('Delete Directory'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      
                      // File operations
                      const Text(
                        'File Operations',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _fileNameController,
                        onChanged: (value) => _fileName = value,
                        decoration: const InputDecoration(
                          labelText: 'File Name',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _fileContentController,
                        onChanged: (value) => _fileContent = value,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'File Content',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isConnected ? _uploadFile : null,
                              child: const Text('Upload File'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isConnected ? _downloadFile : null,
                              child: const Text('Download File'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isConnected ? _deleteFile : null,
                              child: const Text('Delete File'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isConnected ? _renameFile : null,
                              child: const Text('Rename File'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _remotePathController,
                        onChanged: (value) => _remotePath = value,
                        decoration: const InputDecoration(
                          labelText: 'File/Directory Path (for delete/rename)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _newRemotePathController,
                        onChanged: (value) => _newRemotePath = value,
                        decoration: const InputDecoration(
                          labelText: 'New Path (for rename)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // File listing
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'File Listing',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: _isConnected ? () => _listDirectory(_currentDirectory) : null,
                        child: const Text('Refresh Directory'),
                      ),
                      const SizedBox(height: 10),
                      _files.isEmpty
                          ? const Text('No files/directories to display')
                          : SizedBox(
                              height: 200,
                              child: ListView.builder(
                                itemCount: _files.length,
                                itemBuilder: (context, index) {
                                  final file = _files[index];
                                  return ListTile(
                                    leading: Icon(file.isDirectory ? Icons.folder : Icons.insert_drive_file),
                                    title: Text(file.name),
                                    subtitle: Text('${file.isDirectory ? 'Directory' : 'File'} - ${file.size} bytes'),
                                    trailing: Text(file.isDirectory ? 'DIR' : 'FILE'),
                                    onTap: () {
                                      if (file.isDirectory) {
                                        _listDirectory(file.path);
                                      }
                                    },
                                  );
                                },
                              ),
                            ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
