import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_ftp_client/flutter_ftp_client.dart';
import 'package:flutter_ftp_client/flutter_ftp_client_platform_interface.dart';
import 'package:flutter_ftp_client/flutter_ftp_client_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockFlutterFtpClientPlatform
    with MockPlatformInterfaceMixin
    implements FlutterFtpClientPlatform {

  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  final FlutterFtpClientPlatform initialPlatform = FlutterFtpClientPlatform.instance;

  test('$MethodChannelFlutterFtpClient is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelFlutterFtpClient>());
  });

  test('getPlatformVersion', () async {
    FlutterFtpClient flutterFtpClientPlugin = FlutterFtpClient();
    MockFlutterFtpClientPlatform fakePlatform = MockFlutterFtpClientPlatform();
    FlutterFtpClientPlatform.instance = fakePlatform;

    expect(await flutterFtpClientPlugin.getPlatformVersion(), '42');
  });
}
