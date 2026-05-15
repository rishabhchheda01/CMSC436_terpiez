import 'package:flutter_local_notifications/flutter_local_notifications.dart';

const String finderNotificationPayload = 'finder';
const String proximityNotificationChannelId = 'terpie_proximity_v3';
const String proximityNotificationChannelName = 'Terpie proximity';
const String proximityNotificationChannelDescription =
    'Notifies when a Terpie is nearby';

final FlutterLocalNotificationsPlugin localNotifications =
    FlutterLocalNotificationsPlugin();

Future<void> initializeLocalNotifications({
  DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
  bool requestPermission = false,
}) async {
  const initializationSettingsAndroid = AndroidInitializationSettings(
    '@mipmap/ic_launcher',
  );
  const initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
  );

  await localNotifications.initialize(
    settings: initializationSettings,
    onDidReceiveNotificationResponse: onDidReceiveNotificationResponse,
  );

  final android = localNotifications
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  if (requestPermission) {
    await android?.requestNotificationsPermission();
  }
  await android?.createNotificationChannel(
    const AndroidNotificationChannel(
      proximityNotificationChannelId,
      proximityNotificationChannelName,
      description: proximityNotificationChannelDescription,
      importance: Importance.max,
      playSound: true,
      sound: RawResourceAndroidNotificationSound('terpie_close'),
      enableVibration: true,
    ),
  );
}

Future<bool> requestLocalNotificationPermission() async {
  final android = localNotifications
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  return await android?.requestNotificationsPermission() ?? true;
}

Future<NotificationAppLaunchDetails?> getNotificationAppLaunchDetails() {
  return localNotifications.getNotificationAppLaunchDetails();
}

Future<void> showNearbyTerpieNotification(double distanceMeters) async {
  const androidDetails = AndroidNotificationDetails(
    proximityNotificationChannelId,
    proximityNotificationChannelName,
    channelDescription: proximityNotificationChannelDescription,
    importance: Importance.max,
    priority: Priority.max,
    playSound: true,
    sound: RawResourceAndroidNotificationSound('terpie_close'),
    category: AndroidNotificationCategory.alarm,
    visibility: NotificationVisibility.public,
    ticker: 'Terpie nearby',
  );

  await localNotifications.show(
    id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
    title: 'Terpie nearby',
    body: 'A Terpie is within ${distanceMeters.toStringAsFixed(0)} m',
    notificationDetails: const NotificationDetails(android: androidDetails),
    payload: finderNotificationPayload,
  );
}
