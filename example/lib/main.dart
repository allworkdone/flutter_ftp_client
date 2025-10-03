import 'package:flutter/material.dart';
import 'dart:async';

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

  @override
  void initState() {
    super.initState();
  }

  Future<void> _connectToFTP() async {
    try {
      // Create an FTP connection object
      final connection = FtpConnection(
        host: '195.26.255.53', // Replace with actual FTP server
        port: 21,
        username: 'project@ibartstech.com', // Replace with actual username
        password: 'project@apk123@', // Replace with actual password
        isSecure: false, // Set to true for FTPS
        passive: true, // Set to true for passive mode
        timeout: 30000, // 30 seconds timeout
      );

      // Attempt to connect to the FTP server
      bool connected = await FtpClient.connect(connection);

      if (connected) {
        setState(() {
          _status = 'Connected successfully!';
          _isConnected = true;
        });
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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('FTP Client Plugin Example')),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'FTP Connection Status: $_status',
                style: const TextStyle(fontSize: 18),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _isConnected ? null : _connectToFTP,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isConnected ? Colors.grey : Colors.green,
                ),
                child: const Text('Connect to FTP'),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _isConnected ? _disconnectFromFTP : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isConnected ? Colors.red : Colors.grey,
                ),
                child: const Text('Disconnect from FTP'),
              ),
              const SizedBox(height: 20),
              const Text(
                'Note: Update the FTP credentials in the code before testing',
                style: TextStyle(fontSize: 14, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
