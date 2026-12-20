// lib/core/services/notification_service.dart
// Service Notifikasi Lokal Android/iOS untuk Pesantren AI System
// Menghasilkan pop-up banner heads-up saat santri terdeteksi Hadir, Check-Out Pulang, atau ada Izin

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  final Set<String> _shownNotificationIds = {};

  static const String channelId = 'pesantren_ai_alerts';
  static const String channelName = 'Notifikasi Pesantren AI';
  static const String channelDesc =
      'Pemberitahuan instan presensi santri, kepulangan, dan perizinan';

  Future<void> init() async {
    if (_isInitialized) return;

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/launcher_icon');

    const DarwinInitializationSettings initializationSettingsDarwin =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
    );

    await _notificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // Callback saat user tap notifikasi di notification tray
      },
    );

    // Buat Channel Android dengan Importance MAX agar memunculkan pop-up Heads-Up banner di atas layar
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      channelId,
      channelName,
      description: channelDesc,
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    await _notificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // Minta izin notifikasi untuk Android 13+ (POST_NOTIFICATIONS)
    try {
      await _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}

    _isInitialized = true;
  }

  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_isInitialized) {
      await init();
    }

    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDesc,
      icon: '@mipmap/launcher_icon',
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/launcher_icon'),
      color: const Color(0xFF0B4619),
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'Pesantren AI',
      playSound: true,
      enableVibration: true,
      styleInformation: BigTextStyleInformation(
        body,
        contentTitle: title,
        summaryText: 'Pesantren AI System',
      ),
    );

    final NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    await _notificationsPlugin.show(
      id,
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }

  /// Memeriksa daftar notifikasi dari backend, memunculkan pop-up untuk yang belum dibaca
  void processIncomingNotifications(List<dynamic> notifList) {
    for (final notif in notifList) {
      try {
        final String id = notif.id.toString();
        final bool isRead = notif.isRead == true;
        final String title = notif.judul ?? 'Notifikasi Pesantren AI';
        final String message = notif.pesan ?? '';

        // Tampilkan notifikasi jika status belum dibaca dan belum pernah di-pop di sesi ini
        if (!isRead && !_shownNotificationIds.contains(id)) {
          _shownNotificationIds.add(id);
          final int notificationId =
              int.tryParse(id.replaceAll(RegExp(r'[^0-9]'), '')) ??
                  (id.hashCode & 0x7FFFFFFF);

          showNotification(
            id: notificationId,
            title: title,
            body: message,
            payload: id,
          );
        }
      } catch (_) {}
    }
  }
}

