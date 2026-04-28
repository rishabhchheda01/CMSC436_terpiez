import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:terpiez/statistics_state.dart';
import 'package:terpiez/terpie.dart';
import 'package:terpiez/terpiez_view.dart';

class TerpieView extends StatelessWidget {
  const TerpieView({super.key});

  @override
  Widget build(BuildContext context) {
    StatisticsState statisticsState = Provider.of<StatisticsState>(
      context,
      listen: true,
    );

    List<MapEntry<String, Terpie>> terpiez = statisticsState.terpiez.entries
        .toList();

    return SafeArea(
      child: ListView.builder(
        itemCount: terpiez.length,
        itemBuilder: (context, index) {
          Terpie terpie = terpiez[index].value;

          return ListTile(
            title: Text(terpie.name),
            leading: Hero(tag: terpie, child: terpie.thumbnail),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TerpiezView(),
                  settings: RouteSettings(arguments: (terpie)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
