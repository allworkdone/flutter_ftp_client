import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'flutter_ftp_client_method_channel.dart';

abstract class FlutterFtpClientPlatform extends PlatformInterface {
  /// Constructs a FlutterFtpClientPlatform.
  FlutterFtpClientPlatform() : super(token: _token);

  static final Object _token = Object();

  static FlutterFtpClientPlatform _instance = MethodChannelFlutterFtpClient();

  /// The default instance of [FlutterFtpClientPlatform] to use.
  ///
  /// Defaults to [MethodChannelFlutterFtpClient].
  static FlutterFtpClientPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [FlutterFtpClientPlatform] when
  /// they register themselves.
  static set instance(FlutterFtpClientPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
