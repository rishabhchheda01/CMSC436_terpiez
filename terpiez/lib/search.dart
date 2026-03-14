import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'dart:math' as math;

import 'package:terpiez/statistics_state.dart';

class MapViewer extends StatefulWidget {
  const MapViewer({super.key});

  @override
  State<MapViewer> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapViewer> {
  final MapController _controller = MapController();
  bool _isMapReady = false;
  LatLng? _currPos;
  final List<LatLng> terpieLocations = [
    LatLng(38.989769, -76.935945),
    LatLng(38.990312, -76.935410),
    LatLng(38.991374, -76.935759),
    LatLng(38.989685, -76.940644),
  ];
  double distanceToClosest = double.infinity;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  void _recalculateClosestDistance() {
    if (_currPos == null || terpieLocations.isEmpty) {
      distanceToClosest = 0;
      return;
    }

    distanceToClosest = double.infinity;
    for (int i = 0; i < terpieLocations.length; i++) {
      distanceToClosest = math.min(
        distanceToClosest,
        Geolocator.distanceBetween(
          _currPos!.latitude,
          _currPos!.longitude,
          terpieLocations[i].latitude,
          terpieLocations[i].longitude,
        ),
      );
    }
  }

  Future<void> _initLocation() async {
    // Check and request for permission
    PermissionStatus status = await Permission.locationWhenInUse.status;

    if (status.isDenied || status.isRestricted) {
      status = await Permission.locationWhenInUse.request();
    }

    if (status.isPermanentlyDenied) {
      await openAppSettings();
      return;
    }

    if (!(await Geolocator.isLocationServiceEnabled())) {
      Geolocator.openLocationSettings();
      if (!(await Geolocator.isLocationServiceEnabled())) {
        return;
      }
    }

    // Get current position
    Position curr = await Geolocator.getCurrentPosition(
      locationSettings: LocationSettings(accuracy: LocationAccuracy.high),
    );

    setState(() {
      _currPos = LatLng(curr.latitude, curr.longitude);
      _recalculateClosestDistance();
    });

    // Get location stream
    Geolocator.getPositionStream(
      locationSettings: LocationSettings(accuracy: LocationAccuracy.high),
    ).listen((Position pos) {
      setState(() {
        _currPos = LatLng(pos.latitude, pos.longitude);
        _recalculateClosestDistance();
      });
      if (_isMapReady) {
        _controller.moveAndRotate(_currPos!, 19, 0.0);
      }
    });
  }

  List<LatLng> _buildCirclePoints(LatLng center, int radius) {
    const int segments = 80;
    final List<LatLng> points = [];

    for (int i = 0; i <= segments; i++) {
      final double angle =
          2 * math.pi * i / segments; // circumference / num of segments.

      // 111320 is the number of meters in 1 degree lat or long
      // math.cos for points around the circle
      final double dLat = (radius / 111320) * math.cos(angle);

      // meters for 1 deg long will decrease while moving away from equator
      // math.cos for correction of change of length moving away from equator
      final double dLng =
          (radius / (111320 * math.cos(center.latitude * math.pi / 180))) *
          math.sin(angle);

      // Add points to the list to return
      points.add(LatLng(center.latitude + dLat, center.longitude + dLng));
    }

    return points;
  }

  /////////////////////////////////////////////////////////////////////////////////////

  ButtonStyle disabled = ButtonStyle(
    padding: WidgetStateProperty<EdgeInsetsGeometry>.fromMap(
      <WidgetStatesConstraint, EdgeInsetsGeometry>{
        WidgetState.any: EdgeInsetsGeometry.all(10),
      },
    ),

    backgroundColor: WidgetStateColor.fromMap(<WidgetStatesConstraint, Color>{
      WidgetState.any: Colors.grey.shade400,
    }),

    side: WidgetStateBorderSide.fromMap(<WidgetStatesConstraint, BorderSide?>{
      WidgetState.any: BorderSide(width: 2),
    }),
  );

  ButtonStyle enabled = ButtonStyle();

  /////////////////////////////////////////////////////////////////////////////////////

  @override
  Widget build(BuildContext context) {
    final statisticsState = Provider.of<StatisticsState>(
      context,
      listen: false,
    );
    final String distanceLabel = distanceToClosest.isFinite
        ? distanceToClosest.toStringAsFixed(1)
        : '<UNDEFINED>';

    if (_currPos == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return SafeArea(
      child: OrientationBuilder(
        builder: (context, orientation) {
          return Flex(
            direction: orientation == Orientation.portrait
                ? Axis.vertical
                : Axis.horizontal,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(10.0),
                  child: FlutterMap(
                    mapController: _controller,
                    options: MapOptions(
                      initialCenter: _currPos!,
                      initialZoom: 18.0,
                      keepAlive: true,
                      onMapReady: () {
                        _isMapReady = true;
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'edu.umd.terpiez',
                      ),
                      PolygonLayer(
                        polygons: [
                          //Accuracy Cirle
                          Polygon(
                            points: _buildCirclePoints(_currPos!, 20),
                            color: Colors.blue.withAlpha(77),
                            borderColor: Colors.blue.withAlpha(139),
                            borderStrokeWidth: 1,
                          ),
                        ],
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _currPos!,
                            child: Container(
                              height: 1,
                              width: 1,
                              decoration: BoxDecoration(
                                color: Colors.blue,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withAlpha(127),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2.0),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          ...terpieLocations.map((LatLng point) {
                            return Marker(
                              point: point,
                              child: const Icon(Icons.location_on_sharp),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              /* Replace */
              Padding(
                padding: EdgeInsets.all(20.0),
                child: Text(
                  'The closest Terpie is $distanceLabel m away!',
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              LayoutBuilder(
                builder: (context, constraint) {
                  final bool valid = distanceToClosest <= 10.0;

                  return TextButton(
                    onPressed: valid
                        ? statisticsState.incrementTerpiezCount
                        : null,
                    style: ButtonStyle(
                      padding: WidgetStateProperty<EdgeInsetsGeometry>.fromMap(
                        <WidgetStatesConstraint, EdgeInsetsGeometry>{
                          WidgetState.any: EdgeInsetsGeometry.all(10),
                        },
                      ),

                      backgroundColor: WidgetStateColor.fromMap(
                        <WidgetStatesConstraint, Color>{
                          WidgetState.any: valid
                              ? Colors.orangeAccent.withAlpha(200)
                              : Colors.grey.shade400,
                        },
                      ),

                      foregroundColor: WidgetStateColor.fromMap(
                        <WidgetStatesConstraint, Color>{
                          WidgetState.any: valid
                              ? Colors.black
                              : Colors.grey.shade700,
                        },
                      ),

                      side: WidgetStateBorderSide.fromMap(
                        <WidgetStatesConstraint, BorderSide?>{
                          WidgetState.any: valid
                              ? BorderSide(width: 2)
                              : BorderSide(color: Colors.grey.shade400),
                        },
                      ),

                      fixedSize: WidgetStateProperty.fromMap(
                        <WidgetStatesConstraint, Size?>{
                          WidgetState.any: Size.fromWidth(
                            constraint.maxWidth * 0.75,
                          ),
                        },
                      ),
                    ),
                    child: Text("Capture!"),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
