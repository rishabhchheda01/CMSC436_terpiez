import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:terpiez/file_handler.dart';
import 'package:terpiez/notification_helper.dart';
import 'package:terpiez/proximity_background_service.dart';
import 'package:terpiez/redis_controller.dart';
import 'package:terpiez/search.dart';
import 'package:terpiez/statistics.dart';
import 'package:terpiez/statistics_state.dart';
import 'package:terpiez/terpie_list_view.dart';
import 'package:terpiez/connectivity_monitor.dart';

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

final ValueNotifier<int?> _notificationTabRequest = ValueNotifier<int?>(null);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeLocalNotifications(
    onDidReceiveNotificationResponse: (response) {
      if (response.payload == finderNotificationPayload) {
        _notificationTabRequest.value = 1;
      }
    },
  );

  await initializeProximityBackgroundService();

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

    redisController.getCredentials(context).then((_) async {
      try {
        await redisController.addBackup(statisticsState);
      } catch (_) {}
      try {
        await redisController.loadTerpieLocs();
        await scheduleImmediateProximityCheck();
      } catch (_) {}
      // Start monitoring connectivity after credentials are loaded
      connectivityMonitor.startMonitoring();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.paused) {
      scheduleImmediateProximityCheck();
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
                    title: const Text('Clear all data?'),
                    content: const Text(
                      'This will delete your caught Terpiez, reset days active, replace your user ID, and create a fresh account backup when Redis is reachable.',
                    ),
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
                  final caughtTerpiez = stats.terpiez.values.toList();
                  for (final terpie in caughtTerpiez) {
                    await FileHandler.deleteImage(terpie.thumbnailPath);
                    await FileHandler.deleteImage(terpie.imagePath);
                  }
                  await cancelNearbyTerpieNotification();
                  await redis.clearCachedTerpieLocations();
                  await stats.clearData();
                  try {
                    await redis.addBackup(stats);
                  } catch (_) {}
                  try {
                    await redis.loadTerpieLocs();
                    await scheduleImmediateProximityCheck();
                  } catch (_) {}
                  if (mounted) {
                    scaffoldMessenger.showSnackBar(
                      const SnackBar(
                        content: Text('Data cleared and new account created'),
                      ),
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
