import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:terpiez/redis_controller.dart';
import 'package:terpiez/search.dart';
import 'package:terpiez/statistics.dart';
import 'package:terpiez/statistics_state.dart';
import 'package:terpiez/terpie_list_view.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => StatisticsState()),
        ChangeNotifierProvider(create: (context) => RedisController()),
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
  static final items = ['Water', 'Fire', 'Earth'];
  static final icons = [
    Icons.water_drop_rounded,
    Icons.fireplace_rounded,
    Icons.landscape_rounded,
  ];

  final _formKey = GlobalKey<FormState>();
  String user = "";
  String pass = "";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final redisController = context.read<RedisController>();
      await redisController.loadCreds();

      if (!mounted) {
        return;
      }

      if (redisController.redisCreds == false) {
        await _showCredentialsDialog(redisController);
      }
    });
  }

  Future<void> _showCredentialsDialog(RedisController redisController) async {
    await showDialog<void>(
      barrierDismissible: false,
      context: context,
      builder: (dialogContext) {
        return SimpleDialog(
          title: const Text("Enter Redis Credentials"),
          children: [
            Padding(
              padding: EdgeInsets.all(30.0),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      decoration: const InputDecoration(hintText: "User name:"),
                      validator: (value) {
                        if (null == value || value.isEmpty) {
                          return "Required";
                        }
                        return null;
                      },
                      onSaved: (username) {
                        user = username ?? "";
                      },
                    ),
                    TextFormField(
                      obscureText: true,
                      decoration: const InputDecoration(hintText: "Password:"),
                      validator: (value) {
                        if (null == value || value.isEmpty) {
                          return "Required";
                        }
                        return null;
                      },
                      onSaved: (password) {
                        pass = password ?? "";
                      },
                    ),
                  ],
                ),
              ),
            ),
            Center(
              child: SimpleDialogOption(
                child: const Text("Submit"),
                onPressed: () async {
                  if (_formKey.currentState!.validate()) {
                    _formKey.currentState!.save();
                    await redisController.saveCreds(user, pass);
                    Navigator.of(context).pop();
                  }
                },
              ),
            ),
          ],
        );
      },
    );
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
          children: [
            const Statistics(),
            const MapViewer(),
            TerpieView(items: items, icons: icons),
          ],
        ),
      ),
    );
  }
}
