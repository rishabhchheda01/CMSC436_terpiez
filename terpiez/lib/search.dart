import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:terpiez/permission_state.dart';
import 'package:terpiez/statistics_state.dart';

class Search extends StatefulWidget {
  const Search({super.key});

  @override
  State<StatefulWidget> createState() => _SearchState();
}

class _SearchState extends State<Search> {
  _SearchState();

  @override
  Widget build(BuildContext context) {
    // ignore: unused_local_variable
    final statisticsState = Provider.of<StatisticsState>(
      context,
      listen: false,
    );

    // ignore: unused_local_variable
    final permissionStatus = Provider.of<PermissionState>(
      context,
      listen: true,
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
              /* NEED TO REPLACE THIS WITH ACTUAL MAP */
              Expanded(
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: LatLng(38.987202, -76.945999),
                    initialZoom: 10.0,
                    keepAlive: true,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'edu.umd.terpiez',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: LatLng(
                            38.987202,
                            -76.945999,
                          ), //replaced by stream of current location
                          child: Icon(
                            Icons.location_searching_rounded,
                            color: Colors.blue,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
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
