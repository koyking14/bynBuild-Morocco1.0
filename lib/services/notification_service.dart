import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import '../app_config.dart';
import '../app_navigation.dart';
import 'api_service.dart';
import 'app_storage.dart';

@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  if (AppConfig.firebaseConfigured) {
    await Firebase.initializeApp(options: const FirebaseOptions(
      apiKey: AppConfig.firebaseApiKey,
      appId: AppConfig.firebaseAppId,
      messagingSenderId: AppConfig.firebaseSenderId,
      projectId: AppConfig.firebaseProjectId,
    ));
  }
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();
  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  bool _firebaseReady = false;
  bool _oneSignalReady = false;
  bool _tokenRefreshRegistered = false;
  int? _pendingMatchId;

  Future<void> initialize() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await _local.initialize(settings,
        onDidReceiveNotificationResponse: (response) => _openPayload(response.payload));
    final launchDetails = await _local.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      _openPayload(launchDetails?.notificationResponse?.payload);
    }
    await _createChannels();

    if (AppConfig.firebaseConfigured) {
      try {
        await Firebase.initializeApp(options: const FirebaseOptions(
          apiKey: AppConfig.firebaseApiKey,
          appId: AppConfig.firebaseAppId,
          messagingSenderId: AppConfig.firebaseSenderId,
          projectId: AppConfig.firebaseProjectId,
        ));
        _firebaseReady = true;
        FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
        await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
        FirebaseMessaging.onMessage.listen(_showForeground);
        FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteMessage);
        final initial = await FirebaseMessaging.instance.getInitialMessage();
        if (initial != null) _handleRemoteMessage(initial);
      } catch (_) {
        _firebaseReady = false;
      }
    }

    if (AppConfig.oneSignalAppId.isNotEmpty) {
      try {
        await OneSignal.initialize(AppConfig.oneSignalAppId);
        OneSignal.Notifications.addClickListener((event) {
          final data = event.notification.additionalData ?? {};
          _openPayload(jsonEncode(data));
        });
        await OneSignal.Notifications.requestPermission(false);
        _oneSignalReady = true;
        await OneSignal.login(await AppStorage.deviceId());
      } catch (_) {
        _oneSignalReady = false;
      }
    }
    await syncDevice();
  }

  Future<void> _createChannels() async {
    final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    for (final sound in [false, true]) {
      for (final vibration in [false, true]) {
        await android.createNotificationChannel(AndroidNotificationChannel(
          'mp_${sound ? 1 : 0}_${vibration ? 1 : 0}',
          'تنبيهات المغرب+',
          description: 'تنبيهات مباريات وأخبار المنتخبات المغربية',
          importance: Importance.max,
          playSound: sound,
          enableVibration: vibration,
        ));
      }
    }
  }

  Future<void> syncDevice() async {
    final enabled = await AppStorage.enabled();
    final categories = await AppStorage.categories();
    final events = await AppStorage.events();
    final sound = await AppStorage.sound();
    final vibration = await AppStorage.vibration();
    final reminderMatchIds = (await AppStorage.reminderMatches()).toList();
    String? token;
    if (_firebaseReady && enabled) {
      try {
        token = await FirebaseMessaging.instance.getToken();
      } catch (_) {}
      if (!_tokenRefreshRegistered) {
        _tokenRefreshRegistered = true;
        FirebaseMessaging.instance.onTokenRefresh.listen((_) => syncDevice());
      }
    }
    if (_oneSignalReady && enabled) {
      // The backend stores preferences against the same OneSignal external user ID.
    }
    try {
      await ApiService.instance.registerDevice(
        deviceId: await AppStorage.deviceId(), fcmToken: token,
        categories: categories, eventTypes: events, sound: sound,
        vibration: vibration, enabled: enabled, reminderMatchIds: reminderMatchIds,
      );
    } catch (_) {}
  }


  Future<void> _showForeground(RemoteMessage message) async {
    final title = message.notification?.title ?? message.data['title'] ?? 'المغرب+';
    final body = message.notification?.body ?? message.data['body'] ?? 'تحديث جديد';
    final sound = await AppStorage.sound();
    final vibration = await AppStorage.vibration();
    final channelId = 'mp_${sound ? 1 : 0}_${vibration ? 1 : 0}';
    await _local.show(
      message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch,
      title,
      body,
      NotificationDetails(android: AndroidNotificationDetails(
        channelId,
        'تنبيهات المغرب+',
        channelDescription: 'تنبيهات مباريات وأخبار المنتخبات المغربية',
        importance: Importance.max,
        priority: Priority.high,
        playSound: sound,
        enableVibration: vibration,
      )),
      payload: jsonEncode(message.data),
    );
  }

  void _handleRemoteMessage(RemoteMessage message) => _openPayload(jsonEncode(message.data));

  void openPendingNavigation() {
    final id = _pendingMatchId;
    if (id == null || appNavigatorKey.currentState == null) return;
    _pendingMatchId = null;
    appNavigatorKey.currentState!.pushNamed('/match/$id');
  }

  void _openPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      final id = int.tryParse('${data['matchId'] ?? data['match_id'] ?? ''}');
      if (id != null && id > 0) {
        if (appNavigatorKey.currentState == null) {
          _pendingMatchId = id;
        } else {
          appNavigatorKey.currentState!.pushNamed('/match/$id');
        }
      }
    } catch (_) {
      if (kDebugMode) debugPrint('Invalid notification payload');
    }
  }
}
