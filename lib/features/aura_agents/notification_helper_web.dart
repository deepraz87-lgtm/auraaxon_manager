import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:flutter/foundation.dart';

class WebNotificationHelper {
  static bool get isSupported {
    try {
      return globalContext.has('Notification');
    } catch (_) {
      return false;
    }
  }

  static String get permissionStatus {
    try {
      final notif = globalContext['Notification'];
      if (notif != null && notif.isA<JSObject>()) {
        final perm = (notif as JSObject)['permission'];
        return perm?.dartify()?.toString() ?? 'default';
      }
    } catch (e) {
      debugPrint('Permission status check notice: $e');
    }
    return 'default';
  }

  static bool get isGranted => permissionStatus == 'granted';
  static bool get isDenied => permissionStatus == 'denied';

  static Future<String> requestPermission() async {
    final completer = Completer<String>();

    try {
      final callback = ((JSAny? perm) {
        if (!completer.isCompleted) {
          completer.complete(perm?.dartify()?.toString() ?? permissionStatus);
        }
      }).toJS;

      globalContext.callMethod(
        'requestAuraNotificationPermission'.toJS,
        callback,
      );

      // Safety timeout in case user ignores prompt or browser takes long
      Future.delayed(const Duration(seconds: 8), () {
        if (!completer.isCompleted) {
          completer.complete(permissionStatus);
        }
      });
    } catch (e) {
      debugPrint('Web notification permission request note: $e');
      if (!completer.isCompleted) {
        completer.complete(permissionStatus);
      }
    }

    return completer.future;
  }

  static void showSystemNotification({
    required String title,
    required String body,
    String? icon,
  }) {
    try {
      globalContext.callMethod(
        'showAuraSystemNotification'.toJS,
        title.toJS,
        body.toJS,
        (icon ?? 'icons/Icon-192.png').toJS,
      );
    } catch (e) {
      debugPrint('Web system notification trigger note: $e');
    }
  }

  static void playChime() {
    try {
      globalContext.callMethod('playAuraChime'.toJS);
    } catch (e) {
      debugPrint('Web play chime note: $e');
    }
  }
}
