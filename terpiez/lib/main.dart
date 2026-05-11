import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:terpiez/redis_controller.dart';
import 'package:terpiez/search.dart';
import 'package:terpiez/statistics.dart';
import 'package:terpiez/statistics_state.dart';
import 'package:terpiez/terpie_list_view.dart';
import 'package:terpiez/connectivity_monitor.dart';

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void main() {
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
      child: const TerpiezApp(),
    ),
  );
}

class TerpiezApp extends StatelessWidget {
  const TerpiezApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scaffoldMessengerKey: scaffoldMessengerKey,
      title: 'Terpiez',
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: const Color.fromARGB(255, 147, 8, 8)),
      ),
      home: const TerpiezHomePage(),
    );
  }
}

class TerpiezHomePage extends StatefulWidget {
  const TerpiezHomePage({super.key});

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
      child: Scaffold(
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
