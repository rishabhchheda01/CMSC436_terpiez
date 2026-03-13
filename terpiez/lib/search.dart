import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:terpiez/map_viewer.dart';
import 'package:terpiez/statistics_state.dart';

class Search extends StatelessWidget {
  const Search({super.key});

  @override
  Widget build(BuildContext context) {
    // ignore: unused_local_variable
    final statisticsState = Provider.of<StatisticsState>(
      context,
      listen: false,
    );

    return SafeArea(
      child: OrientationBuilder(
        builder: (context, orientation) {
          return Flex(
            direction: orientation == Orientation.portrait
                ? Axis.vertical
                : Axis.horizontal,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              MapViewer(),
              /* Replace */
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
    );
  }
}
