import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:terpiez/redis_controller.dart';
import 'dart:math' as math;

import 'package:terpiez/statistics_state.dart';

class MapViewer extends StatefulWidget {
  const MapViewer({super.key});

  @override
  State<MapViewer> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapViewer> {
  final MapController _controller = MapController();
  StreamSubscription<Position>? _positionSubscription;
  bool _isMapReady = false;
  bool _terpiesLoaded = false;
  bool _didInitTerpiez = false;
  LatLng? _currPos;
  String? _locationError;
  Map<LatLng, String> terpieLocations = {};
  double distanceToClosest = double.infinity;
  LatLng? locOfClosest;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitTerpiez) {
      _didInitTerpiez = true;
      _initTerpiez();
    }
  }

  void _recalculateClosestDistance() {
    if (_currPos == null || terpieLocations.isEmpty) {
      distanceToClosest = 0;
      return;
    }

    distanceToClosest = double.infinity;
    for (LatLng point in terpieLocations.keys) {
      final dist = Geolocator.distanceBetween(
        _currPos!.latitude,
        _currPos!.longitude,
        point.latitude,
        point.longitude,
      );
      if (distanceToClosest > dist) {
        distanceToClosest = dist;
        locOfClosest = point;
      }
    }
  }

  Future<void> _initLocation() async {
    try {
      PermissionStatus status = await Permission.locationWhenInUse.status;

      if (status.isDenied || status.isRestricted) {
        status = await Permission.locationWhenInUse.request();
      }

      if (status.isPermanentlyDenied) {
        await openAppSettings();
        if (mounted) {
          setState(() {
            _locationError = 'Location permission is required to use Search.';
          });
        }
        return;
      }

      if (!(await Geolocator.isLocationServiceEnabled())) {
        await Geolocator.openLocationSettings();
        if (!(await Geolocator.isLocationServiceEnabled())) {
          if (mounted) {
            setState(() {
              _locationError = 'Location services are turned off.';
            });
          }
          return;
        }
      }

      Position? curr;
      try {
        curr = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
          ),
        );
      } catch (error) {
        debugPrint('getCurrentPosition failed: $error');
        curr = await Geolocator.getLastKnownPosition();
      }

      if (!mounted) return;

      if (curr == null) {
        setState(() {
          _locationError = 'Unable to determine your current location.';
        });
        return;
      }

      final resolvedPosition = curr;

      setState(() {
        _currPos = LatLng(
          resolvedPosition.latitude,
          resolvedPosition.longitude,
        );
        _recalculateClosestDistance();
      });

      await _positionSubscription?.cancel();
      try {
        _positionSubscription =
            Geolocator.getPositionStream(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.medium,
              ),
            ).listen(
              (Position pos) {
                if (!mounted) return;
                setState(() {
                  _currPos = LatLng(pos.latitude, pos.longitude);
                  _recalculateClosestDistance();
                });
                if (_isMapReady) {
                  _controller.moveAndRotate(_currPos!, 19, 0.0);
                }
              },
              onError: (Object error, StackTrace stackTrace) {
                debugPrint('Location stream failed: $error');
                _positionSubscription?.cancel();
                _positionSubscription = null;
                if (mounted) {
                  setState(() {
                    _locationError =
                        'Live location updates stopped. Using the last known position.';
                  });
                }
              },
              cancelOnError: true,
            );
      } catch (error) {
        debugPrint('getPositionStream failed: $error');
        if (mounted) {
          setState(() {
            _locationError =
                'Live location updates are unavailable on this device.';
          });
        }
      }
    } catch (error) {
      debugPrint('Location initialization failed: $error');
      if (mounted) {
        setState(() {
          _locationError = 'Could not initialize location services.';
        });
      }
    }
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

  void _initTerpiez() async {
    RedisController controller = Provider.of<RedisController>(
      context,
      listen: false,
    );
    StatisticsState statisticsState = Provider.of<StatisticsState>(
      context,
      listen: true,
    );
    final found = statisticsState.terpiez.keys;
    await controller.loadTerpieLocs();
    if (!mounted) return;
    setState(() {
      terpieLocations = controller.terpiezLocations;
      terpieLocations.removeWhere((key, value) {
        return found.contains(value);
      });
      _terpiesLoaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final statisticsState = Provider.of<StatisticsState>(context, listen: true);

    final redisController = Provider.of<RedisController>(context, listen: true);

    if (_locationError != null) {
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Text(
              _locationError!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      );
    }

    final String distanceLabel = distanceToClosest.isFinite
        ? distanceToClosest.toStringAsFixed(1)
        : '<UNDEFINED>';

    if (_currPos == null || !_terpiesLoaded) {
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
                            points: _buildCirclePoints(_currPos!, 15),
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
                          ...terpieLocations.keys.map((LatLng point) {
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
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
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
                      final bool valid = (distanceToClosest <= 10.0);

                      return TextButton(
                        onPressed: valid
                            ? () async {
                                await statisticsState.catchTerpie(
                                  redisController,
                                  locOfClosest!,
                                  terpieLocations[locOfClosest]!,
                                );
                                setState(() {
                                  terpieLocations.remove(locOfClosest);
                                });
                              }
                            : null,
                        style: ButtonStyle(
                          padding:
                              WidgetStateProperty<EdgeInsetsGeometry>.fromMap(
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
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    super.dispose();
  }
}
