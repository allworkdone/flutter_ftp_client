
import 'flutter_ftp_client_platform_interface.dart';

class FlutterFtpClient {
  Future<String?> getPlatformVersion() {
    return FlutterFtpClientPlatform.instance.getPlatformVersion();
  }
}
