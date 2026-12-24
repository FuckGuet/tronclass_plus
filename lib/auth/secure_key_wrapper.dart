import 'package:flutter/services.dart';

/// 零第三方插件的系统级密钥封装通道（Android 端走 AndroidKeyStore AES-256-GCM）。
///
/// 在非 Android 平台或测试环境中自动返回 null，由上层平滑降级兼容。
class SecureKeyWrapper {
  SecureKeyWrapper._();

  static const _channel = MethodChannel('tronclass/secure_keystore');

  static Future<Uint8List?> wrap(Uint8List plain) async {
    try {
      return await _channel.invokeMethod<Uint8List>('wrapKey', {'data': plain});
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<Uint8List?> unwrap(Uint8List wrapped) async {
    try {
      return await _channel.invokeMethod<Uint8List>(
        'unwrapKey',
        {'data': wrapped},
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
