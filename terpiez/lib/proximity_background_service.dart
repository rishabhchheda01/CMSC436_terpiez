import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:terpiez/notification_helper.dart';
import 'package:workmanager/workmanager.dart';

const String proximityBackgroundTaskName = 'terpie_proximity_check';
const Duration _serviceCheckInterval = Duration(seconds: 10);
const Duration _nearbyNotificationCooldown = Duration(seconds: 30);
const Duration _stalePositionLimit = Duration(seconds: 20);

Future<void> initializeProximityBackgroundService() async {
  await _configureForegroundLocationService();
  await Workmanager().initialize(proximityCallbackDispatcher);
  await Workmanager().registerPeriodicTask(
    'terpie-proximity-periodic',
    proximityBackgroundTaskName,
    frequency: const Duration(minutes: 15),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
  );
  await scheduleImmediateProximityCheck();
}

Future<void> scheduleImmediateProximityCheck() async {
  await startProximityForegroundService();
  await Workmanager().registerOneOffTask(
    'terpie-proximity-immediate',
    proximityBackgroundTaskName,
    existingWorkPolicy: ExistingWorkPolicy.replace,
    outOfQuotaPolicy: OutOfQuotaPolicy.runAsNonExpeditedWorkRequest,
  );
}

Future<void> startProximityForegroundService() async {
  final permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever ||
      permission == LocationPermission.unableToDetermine) {
    return;
  }

  final service = FlutterBackgroundService();
  try {
    if (!await service.isRunning()) {
      await service.startService();
    }
    service.invoke('checkNow');
  } catch (_) {}
}

Future<void> _configureForegroundLocationService() async {
  final service = FlutterBackgroundService();
  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: proximityForegroundServiceStart,
      autoStart: false,
      autoStartOnBoot: true,
      isForegroundMode: true,
      notificationChannelId: proximityServiceChannelId,
      initialNotificationTitle: 'Terpiez',
      initialNotificationContent: 'Watching for nearby Terpiez',
      foregroundServiceNotificationId: proximityServiceNotificationId,
      foregroundServiceTypes: const [AndroidForegroundType.location],
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: proximityForegroundServiceStart,
      onBackground: proximityIosBackground,
    ),
  );
}

@pragma('vm:entry-point')
void proximityCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      if (task == proximityBackgroundTaskName) {
        WidgetsFlutterBinding.ensureInitialized();
        DartPluginRegistrant.ensureInitialized();
        await initializeLocalNotifications();
        await _checkForNearbyTerpie();
      }
    } catch (_) {}
    return Future.value(true);
  });
}

@pragma('vm:entry-point')
Future<bool> proximityIosBackground(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await initializeLocalNotifications();
  await _checkForNearbyTerpie();
  return true;
}

@pragma('vm:entry-point')
void proximityForegroundServiceStart(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await initializeLocalNotifications();

  if (service is AndroidServiceInstance) {
    await service.setAsForegroundService();
    await service.setForegroundNotificationInfo(
      title: 'Terpiez',
      content: 'Watching for nearby Terpiez',
    );
  }

  service.on('checkNow').listen((event) {
    _checkForNearbyTerpie();
  });

  Timer.periodic(_serviceCheckInterval, (timer) async {
    await _checkForNearbyTerpie();
  });

  await _checkForNearbyTerpie();
}

Future<void> _checkForNearbyTerpie() async {
  final dir = await getApplicationDocumentsDirectory();
  final file = File('${dir.path}/terpie_locations.json');
  if (!await file.exists()) {
    await cancelNearbyTerpieNotification();
    return;
  }

  final raw = await file.readAsString();
  final decoded = jsonDecode(raw);
  if (decoded is! List) {
    await cancelNearbyTerpieNotification();
    return;
  }

  final pref = await SharedPreferences.getInstance();
  await pref.reload();
  final caught = (pref.getStringList('TerpieList') ?? <String>[])
      .map((item) {
        final splitAt = item.indexOf(':');
        return splitAt == -1 ? null : item.substring(0, splitAt);
      })
      .nonNulls
      .toSet();

  Position? pos;
  try {
    pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );
  } catch (_) {
    pos = await Geolocator.getLastKnownPosition();
    if (pos == null ||
        DateTime.now().difference(pos.timestamp) > _stalePositionLimit) {
      await cancelNearbyTerpieNotification();
      return;
    }
  }

  double closestDistance = double.infinity;

  for (final item in decoded) {
    if (item is! Map) continue;
    final id = item['id']?.toString();
    final lat = (item['lat'] as num?)?.toDouble();
    final lon = (item['lon'] as num?)?.toDouble();
    if (id == null || lat == null || lon == null || caught.contains(id)) {
      continue;
    }

    final dist = Geolocator.distanceBetween(
      pos.latitude,
      pos.longitude,
      lat,
      lon,
    );
    if (dist < closestDistance) {
      closestDistance = dist;
    }
  }

  if (closestDistance.isFinite && closestDistance <= 20.0) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final lastNearbyNotification =
        pref.getInt('LastNearbyTerpieNotificationAt') ?? 0;
    if (now - lastNearbyNotification <
        _nearbyNotificationCooldown.inMilliseconds) {
      return;
    }
    await pref.setInt('LastNearbyTerpieNotificationAt', now);
    await showNearbyTerpieNotification(closestDistance);
  } else {
    await cancelNearbyTerpieNotification();
  }
}
