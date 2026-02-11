import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Terpiez',
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: const Color.fromARGB(255, 147, 8, 8)),
      ),
      home: const MyHomePage(),
    );
  }
}

class TerpiezView extends StatelessWidget {
  const TerpiezView({super.key});

  @override
  Widget build(BuildContext context) {
    final (name, icon) =
        ModalRoute.of(context)!.settings.arguments as (String, IconData);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Details',
          style: Theme.of(context).textTheme.displayMedium,
        ),
        backgroundColor: const Color.fromARGB(255, 183, 93, 199),
        centerTitle: true,
        toolbarHeight: 100.0,
      ),
      body: Center(
        child: OrientationBuilder(
          builder: (context, orientation) {
            return Flex(
              direction: orientation == Orientation.portrait
                  ? Axis.vertical
                  : Axis.horizontal,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                LayoutBuilder(
                  builder: (context, constraint) {
                    return Icon(
                      icon,
                      size: orientation == Orientation.portrait
                          ? constraint.biggest.shortestSide / 2
                          : constraint.biggest.shortestSide / 1.5,
                    );
                  },
                ),
                Padding(
                  padding: EdgeInsets.all(35.0),
                  child: Text(
                    name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class MyHomePage extends StatelessWidget {
  const MyHomePage({super.key});
  static final items = ['Water', 'Fire', 'Earth'];
  static final icons = [
    Icons.water_drop_rounded,
    Icons.fireplace_rounded,
    Icons.landscape_rounded,
  ];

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
            // Statistics
            SafeArea(
              child: Padding(
                padding: EdgeInsets.all(40.0),
                child: Center(
                  child: Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.all(10.0),
                        child: Text(
                          'You have captured 18 Terpiez!',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'You have played for 3 days!',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Search
            SafeArea(
              child: OrientationBuilder(
                builder: (context, orientation) {
                  return Flex(
                    direction: orientation == Orientation.portrait
                        ? Axis.vertical
                        : Axis.horizontal,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          return Icon(
                            Icons.map_rounded,
                            size: constraints.biggest.shortestSide,
                          );
                        },
                      ),
                      Padding(
                        padding: EdgeInsets.all(30.0),
                        child: Text(
                          'The closest Terpie is 1.4 miles away!',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            // List
            SafeArea(
              child: ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final terpie = items[index];
                  final icon = icons[index];
                  return ListTile(
                    title: Text(terpie),
                    leading: Icon(icon),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const TerpiezView(),
                          settings: RouteSettings(arguments: (terpie, icon)),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
