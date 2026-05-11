import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:terpiez/statistics_state.dart';

class Statistics extends StatelessWidget {
  const Statistics({super.key});

  @override
  Widget build(BuildContext context) {
    final statisticState = Provider.of<StatisticsState>(context, listen: true);

    if (!statisticState.isReady) {
      return const SafeArea(child: Center(child: CircularProgressIndicator()));
    }

    final numTerpiez = statisticState.terpiezCount;
    final daysActive = DateTime.now()
        .difference(statisticState.dateCreated!)
        .inDays;
    final user = statisticState.userId;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(40.0),
        child: Center(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.all(10.0),
                child: Text(
                  'You have captured $numTerpiez Terpiez!',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Expanded(
                child: Text(
                  'You have played for $daysActive days!',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Expanded(
                child: Text(
                  'User ID: $user',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
