import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:terpiez/statistics_state.dart';

class Search extends StatelessWidget {
  const Search({super.key});

  @override
  Widget build(BuildContext context) {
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
              LayoutBuilder(
                builder: (context, constraints) {
                  return GestureDetector(
                    child: Icon(
                      Icons.map_rounded,
                      size: constraints.biggest.shortestSide,
                    ),
                    onTap: () => statisticsState.incrementTerpiezCount(),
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
    );
  }
}
