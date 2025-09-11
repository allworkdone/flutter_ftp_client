#include "include/flutter_ftp_client/flutter_ftp_client_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "flutter_ftp_client_plugin.h"

void FlutterFtpClientPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  flutter_ftp_client::FlutterFtpClientPlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
