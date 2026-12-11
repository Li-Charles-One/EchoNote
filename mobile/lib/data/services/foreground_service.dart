import 'dart:io';

import 'package:flutter/services.dart';

class ForegroundRecordingService {
  static const _channel = MethodChannel('com.echonote/foreground_service');

  Future<void> start({required String title, required String content}) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('startService', {
        'title': title,
        'content': content,
      });
    } catch (_) {}
  }

  Future<void> update({required String title, required String content}) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('updateNotification', {
        'title': title,
        'content': content,
      });
    } catch (_) {}
  }

  Future<void> stop() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('stopService');
    } catch (_) {}
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    if (!Platform.isAndroid) return true;
    try {
      final result = await _channel.invokeMethod<bool>(
        'isIgnoringBatteryOptimizations',
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('requestIgnoreBatteryOptimizations');
    } catch (_) {}
  }
}
