import 'package:flutter_local_notifications/flutter_local_notifications.dart';

const String finderNotificationPayload = 'finder';
const String proximityNotificationChannelId = 'terpie_proximity_v4';
const String proximityNotificationChannelName = 'Terpie proximity';
const String proximityNotificationChannelDescription =
    'Notifies when a Terpie is nearby';
const String proximityServiceChannelId = 'terpie_location_service';
const String proximityServiceChannelName = 'Terpie location service';
const int proximityServiceNotificationId = 43620;
const int nearbyTerpieNotificationId = 43621;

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
  await android?.createNotificationChannel(
    const AndroidNotificationChannel(
      proximityServiceChannelId,
      proximityServiceChannelName,
      description: 'Keeps nearby Terpie checks active in the background',
      importance: Importance.low,
      playSound: false,
      enableVibration: false,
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
    id: nearbyTerpieNotificationId,
    title: 'Terpie nearby',
    body: 'Nearest Terpie is ${distanceMeters.toStringAsFixed(1)} m away',
    notificationDetails: const NotificationDetails(android: androidDetails),
    payload: finderNotificationPayload,
  );
}

Future<void> cancelNearbyTerpieNotification() async {
  await localNotifications.cancel(id: nearbyTerpieNotificationId);
}
