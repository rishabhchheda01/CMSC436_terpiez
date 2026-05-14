import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:terpiez/redis_controller.dart';
import 'package:terpiez/search.dart';
import 'package:terpiez/statistics.dart';
import 'package:terpiez/statistics_state.dart';
import 'package:terpiez/terpie_list_view.dart';
import 'package:terpiez/connectivity_monitor.dart';

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

const String _backgroundTaskName = 'terpie_proximity_check';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      if (task == _backgroundTaskName) {
        // read persisted terpie locations
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/terpie_locations.json');
        if (!await file.exists()) return Future.value(true);
        final raw = await file.readAsString();
        final List decoded = jsonDecode(raw) as List;

        // get last known or current location
        Position? pos;
        try {
          pos = await Geolocator.getLastKnownPosition();
          pos ??= await Geolocator.getCurrentPosition();
        } catch (_) {
          return Future.value(true);
        }

        // check distances
        for (final item in decoded) {
          final lat = (item['lat'] as num).toDouble();
          final lon = (item['lon'] as num).toDouble();
          final dist = Geolocator.distanceBetween(
            pos.latitude,
            pos.longitude,
            lat,
            lon,
          );
          if (dist <= 20.0 && dist > 10.0) {
            // send a local notification
            final androidDetails = AndroidNotificationDetails(
              'terpie_channel',
              'Terpie proximity',
              channelDescription: 'Notifies when a Terpie is nearby',
              importance: Importance.max,
              priority: Priority.high,
            );
            final platformDetails = NotificationDetails(
              android: androidDetails,
            );
            await FlutterLocalNotificationsPlugin().show(
              0,
              'Terpie nearby',
              'A Terpie is within ${dist.toStringAsFixed(0)} m',
              platformDetails,
            );
            break;
          }
        }
      }
    } catch (_) {}
    return Future.value(true);
  });
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize local notifications
  final initializationSettingsAndroid = AndroidInitializationSettings(
    '@mipmap/ic_launcher',
  );
  final initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
  );
  flutterLocalNotificationsPlugin.initialize(initializationSettings);

  // initialize background task runner
  Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
  // schedule periodic checks (minimum 15 minutes on Android)
  Workmanager().registerPeriodicTask(
    'terpie-proximity-periodic',
    _backgroundTaskName,
    frequency: const Duration(minutes: 15),
  );

  // Check if the app was launched from a notification and set initial tab
  int initialTabIndex = 0;
  flutterLocalNotificationsPlugin
      .getNotificationAppLaunchDetails()
      .then((details) {
        if (details != null && details.didNotificationLaunchApp) {
          final payload = details.notificationResponse?.payload ?? '';
          if (payload == 'finder') initialTabIndex = 1;
        }
      })
      .whenComplete(() {
        runApp(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (context) => StatisticsState()),
              ChangeNotifierProvider(create: (context) => RedisController()),
              ChangeNotifierProvider(
                create: (context) => ConnectivityMonitor(
                  redisController: Provider.of<RedisController>(
                    context,
                    listen: false,
                  ),
                  scaffoldMessengerKey: scaffoldMessengerKey,
                ),
              ),
            ],
            child: TerpiezApp(initialTabIndex: initialTabIndex),
          ),
        );
      });
}

class TerpiezApp extends StatelessWidget {
  const TerpiezApp({super.key, this.initialTabIndex = 0});
  final int initialTabIndex;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scaffoldMessengerKey: scaffoldMessengerKey,
      title: 'Terpiez',
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: const Color.fromARGB(255, 147, 8, 8)),
      ),
      home: TerpiezHomePage(initialTabIndex: initialTabIndex),
    );
  }
}

class TerpiezHomePage extends StatefulWidget {
  const TerpiezHomePage({super.key, this.initialTabIndex = 0});
  final int initialTabIndex;

  @override
  State<TerpiezHomePage> createState() => _TerpiezHomePageState();
}

class _TerpiezHomePageState extends State<TerpiezHomePage> {
  @override
  void initState() {
    super.initState();

    final redisController = Provider.of<RedisController>(
      context,
      listen: false,
    );
    final statisticsState = Provider.of<StatisticsState>(
      context,
      listen: false,
    );
    final connectivityMonitor = Provider.of<ConnectivityMonitor>(
      context,
      listen: false,
    );

    redisController.getCredentials(context).then((_) {
      redisController.addBackup(statisticsState);
      // Start monitoring connectivity after credentials are loaded
      connectivityMonitor.startMonitoring();
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTabIndex,
      child: Scaffold(
        drawer: Drawer(
          child: ListView(
            children: [
              const DrawerHeader(child: Text('Settings')),
              FutureBuilder<SharedPreferences>(
                future: SharedPreferences.getInstance(),
                builder: (context, snap) {
                  final pref = snap.data;
                  final enabled = pref?.getBool('soundEnabled') ?? true;
                  return SwitchListTile(
                    title: const Text('Enable app sounds'),
                    value: enabled,
                    onChanged: (v) async {
                      final p = await SharedPreferences.getInstance();
                      await p.setBool('soundEnabled', v);
                      setState(() {});
                    },
                  );
                },
              ),
              ListTile(
                title: const Text('Clear data'),
                subtitle: const Text('Remove user id and caught Terpiez'),
                onTap: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Confirm'),
                      content: const Text('Clear all local data?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: const Text('Confirm'),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    final stats = Provider.of<StatisticsState>(
                      context,
                      listen: false,
                    );
                    await stats.clearData();
                    final redis = Provider.of<RedisController>(
                      context,
                      listen: false,
                    );
                    try {
                      await redis.addBackup(stats);
                    } catch (_) {}
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Data cleared')),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
        appBar: AppBar(
          title: Text(
            "Terpiez",
            style: Theme.of(context).textTheme.displayMedium,
          ),
          centerTitle: true,
          backgroundColor: const Color.fromARGB(255, 242, 146, 178),
          bottom: TabBar(
            tabs: [
              Tab(icon: Icon(Icons.query_stats_rounded), text: 'Statistics'),
              Tab(icon: Icon(Icons.search), text: 'Search'),
              Tab(icon: Icon(Icons.list), text: "List"),
            ],
            indicatorColor: Colors.white,
          ),
        ),
        body: TabBarView(
          children: [const Statistics(), const MapViewer(), TerpieView()],
        ),
      ),
    );
  }
}
