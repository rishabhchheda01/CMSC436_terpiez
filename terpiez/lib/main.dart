import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:convert';
import 'dart:ui';
import 'package:geolocator/geolocator.dart';
import 'package:terpiez/notification_helper.dart';
import 'package:terpiez/redis_controller.dart';
import 'package:terpiez/search.dart';
import 'package:terpiez/statistics.dart';
import 'package:terpiez/statistics_state.dart';
import 'package:terpiez/terpie_list_view.dart';
import 'package:terpiez/connectivity_monitor.dart';

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

const String _backgroundTaskName = 'terpie_proximity_check';

final ValueNotifier<int?> _notificationTabRequest = ValueNotifier<int?>(null);

Future<void> _scheduleImmediateProximityCheck() async {
  await Workmanager().registerOneOffTask(
    'terpie-proximity-immediate-${DateTime.now().millisecondsSinceEpoch}',
    _backgroundTaskName,
  );
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      if (task == _backgroundTaskName) {
        WidgetsFlutterBinding.ensureInitialized();
        DartPluginRegistrant.ensureInitialized();
        await initializeLocalNotifications();

        // read persisted terpie locations
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/terpie_locations.json');
        if (!await file.exists()) return Future.value(true);
        final raw = await file.readAsString();
        final List decoded = jsonDecode(raw) as List;
        final pref = await SharedPreferences.getInstance();
        final caught = (pref.getStringList('TerpieList') ?? <String>[])
            .map((item) {
              final splitAt = item.indexOf(':');
              return splitAt == -1 ? null : item.substring(0, splitAt);
            })
            .nonNulls
            .toSet();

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
          final id = item['id']?.toString();
          if (id == null || caught.contains(id)) continue;
          final lat = (item['lat'] as num).toDouble();
          final lon = (item['lon'] as num).toDouble();
          final dist = Geolocator.distanceBetween(
            pos.latitude,
            pos.longitude,
            lat,
            lon,
          );
          if (dist <= 20.0 && dist > 10.0) {
            await showNearbyTerpieNotification(dist);
            break;
          }
        }
      }
    } catch (_) {}
    return Future.value(true);
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeLocalNotifications(
    onDidReceiveNotificationResponse: (response) {
      if (response.payload == finderNotificationPayload) {
        _notificationTabRequest.value = 1;
      }
    },
  );

  // initialize background task runner
  await Workmanager().initialize(callbackDispatcher);
  // schedule periodic checks (minimum 15 minutes on Android)
  await Workmanager().registerPeriodicTask(
    'terpie-proximity-periodic',
    _backgroundTaskName,
    frequency: const Duration(minutes: 15),
  );
  await _scheduleImmediateProximityCheck();

  // Check if the app was launched from a notification and set initial tab
  int initialTabIndex = 0;
  final details = await getNotificationAppLaunchDetails();
  if (details != null && details.didNotificationLaunchApp) {
    final payload = details.notificationResponse?.payload ?? '';
    if (payload == finderNotificationPayload) initialTabIndex = 1;
  }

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
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 147, 8, 8),
        ),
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

class _TerpiezHomePageState extends State<TerpiezHomePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController _tabController;
  late final VoidCallback _notificationTabListener;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      initialIndex: widget.initialTabIndex,
      vsync: this,
    );
    _notificationTabListener = () {
      final index = _notificationTabRequest.value;
      if (index == null || !mounted) return;
      _tabController.animateTo(index);
      _notificationTabRequest.value = null;
    };
    _notificationTabRequest.addListener(_notificationTabListener);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      requestLocalNotificationPermission();
    });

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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.paused) {
      _scheduleImmediateProximityCheck();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationTabRequest.removeListener(_notificationTabListener);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                final stats = Provider.of<StatisticsState>(
                  context,
                  listen: false,
                );
                final redis = Provider.of<RedisController>(
                  context,
                  listen: false,
                );
                final scaffoldMessenger = ScaffoldMessenger.of(context);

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
                  await stats.clearData();
                  try {
                    await redis.addBackup(stats);
                  } catch (_) {}
                  if (mounted) {
                    scaffoldMessenger.showSnackBar(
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
          controller: _tabController,
          tabs: [
            Tab(icon: Icon(Icons.query_stats_rounded), text: 'Statistics'),
            Tab(icon: Icon(Icons.search), text: 'Search'),
            Tab(icon: Icon(Icons.list), text: "List"),
          ],
          indicatorColor: Colors.white,
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [const Statistics(), const MapViewer(), TerpieView()],
      ),
    );
  }
}
