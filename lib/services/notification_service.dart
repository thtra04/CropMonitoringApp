import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'dart:ui' show Color;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    tz.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));
    } catch (e) {
      // Fallback if location not found
    }

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) async {
        // Handle notification tap
      },
    );
    
    // Request permissions for Android 13+
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    
    // Request exact alarm permission for Android 12+
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestExactAlarmsPermission();
    
    debugPrint('✅ Notification permissions requested');
  }

  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    bool priority = false, // true = urgent/today
  }) async {
    try {
      final tzScheduledDate = tz.TZDateTime.from(scheduledDate, tz.local);
      debugPrint('📅 Scheduling notification:');
      debugPrint('   ID: $id');
      debugPrint('   Title: $title');
      debugPrint('   Body: $body');
      debugPrint('   Scheduled: $scheduledDate');
      debugPrint('   TZ Scheduled: $tzScheduledDate');
      
      await flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        tzScheduledDate,
        NotificationDetails(
          android: AndroidNotificationDetails(
            priority ? 'crop_urgent_channel' : 'crop_reminder_channel',
            priority ? 'Nhắc nhở KHẨN' : 'Nhắc nhở canh tác',
            channelDescription: priority 
              ? 'Thông báo KHẨN cần xử lý ngay hôm nay'
              : 'Thông báo nhắc nhở về công việc canh tác',
            importance: Importance.max,
            priority: priority ? Priority.max : Priority.high,
            enableVibration: true,
            playSound: true,
            ticker: priority ? '⚡ Nhắc nhở KHẨN' : 'Nhắc nhở canh tác',
            category: priority ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder,
            visibility: priority ? NotificationVisibility.public : NotificationVisibility.private,
            color: priority ? const Color(0xFFFF5722) : const Color(0xFF4CAF50),
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
      
      debugPrint('✅ Notification scheduled successfully');
      
      // Verify notification was scheduled
      final pendingNotifications = await flutterLocalNotificationsPlugin.pendingNotificationRequests();
      debugPrint('📋 Total pending notifications: ${pendingNotifications.length}');
      final thisNotification = pendingNotifications.where((n) => n.id == id).firstOrNull;
      if (thisNotification != null) {
        debugPrint('   ✓ Confirmed: Notification $id is in pending list');
      } else {
        debugPrint('   ⚠️ Warning: Notification $id NOT found in pending list');
      }
    } catch (e) {
      debugPrint('❌ Error scheduling notification: $e');
      rethrow;
    }
  }

  Future<void> cancelNotification(int id) async {
    await flutterLocalNotificationsPlugin.cancel(id);
  }

  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    try {
      debugPrint('🔔 Showing IMMEDIATE notification:');
      debugPrint('   ID: $id');
      debugPrint('   Title: $title');
      debugPrint('   Body: $body');
      
      await flutterLocalNotificationsPlugin.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'crop_reminder_channel',
            'Nhắc nhở canh tác',
            channelDescription: 'Thông báo nhắc nhở về công việc canh tác',
            importance: Importance.max,
            priority: Priority.high,
            enableVibration: true,
            playSound: true,
            ticker: 'Nhắc nhở canh tác',
          ),
        ),
      );
      
      debugPrint('✅ Immediate notification sent successfully');
    } catch (e) {
      debugPrint('❌ Error showing immediate notification: $e');
      rethrow;
    }
  }

  Future<void> cancelAllNotifications() async {
    await flutterLocalNotificationsPlugin.cancelAll();
  }
  
  // Test notification - sẽ hiện sau 5 giây
  Future<void> testNotification() async {
    debugPrint('🧪 Testing notification IMMEDIATELY...');
    
    // Test 1: Show immediate notification with SIMPLE settings
    try {
      await flutterLocalNotificationsPlugin.show(
        88888,
        '🔔 TEST THÔNG BÁO',
        'Nếu thấy dòng này = App có thể gửi notification!',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'test_channel',
            'Test Channel',
            channelDescription: 'Channel for testing notifications',
            importance: Importance.max,
            priority: Priority.high,
            enableVibration: true,
            playSound: true,
            showWhen: true,
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );
      debugPrint('✅ Simple notification sent');
    } catch (e) {
      debugPrint('❌ Error sending simple notification: $e');
    }
    
    // Test 2: Schedule for 5 seconds later
    final testTime = DateTime.now().add(const Duration(seconds: 5));
    debugPrint('🧪 Test notification scheduled for: $testTime');
    
    await scheduleNotification(
      id: 99999,
      title: '🧪 Test SAU 5 GIÂY',
      body: 'Nếu bạn thấy thông báo này, schedule notification đã hoạt động!',
      scheduledDate: testTime,
      priority: false,
    );
  }
  
  // Check notification permissions
  Future<bool> checkPermissions() async {
    final android = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    
    if (android != null) {
      final notifPermission = await android.areNotificationsEnabled();
      debugPrint('📱 Notification permission: ${notifPermission ?? false}');
      return notifPermission ?? false;
    }
    return false;
  }
  
  // Request permissions again if needed
  Future<void> requestPermissions() async {
    debugPrint('🔔 Requesting notification permissions...');
    
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestExactAlarmsPermission();
        
    debugPrint('✅ Permission request completed');
  }
}
