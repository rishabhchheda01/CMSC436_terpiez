import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:terpiez/redis_controller.dart';
import 'package:terpiez/catch_dialog.dart';
import 'package:terpiez/connectivity_monitor.dart';
import 'package:terpiez/notification_helper.dart';
import 'package:terpiez/proximity_background_service.dart';
import 'dart:math' as math;
import 'package:sensors_plus/sensors_plus.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:terpiez/statistics_state.dart';

class MapViewer extends StatefulWidget {
  const MapViewer({super.key});

  @override
  State<MapViewer> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapViewer> {
  final MapController _controller = MapController();
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  bool _isMapReady = false;
  bool _terpiesLoaded = false;
  bool _didInitTerpiez = false;
  bool _isCatching = false;
  LatLng? _currPos;
  String? _locationError;
  Map<LatLng, String> terpieLocations = {};
  double distanceToClosest = double.infinity;
  LatLng? locOfClosest;
  bool _proximityNotified = false;
  final AudioPlayer _audioPlayer = AudioPlayer();
  static const double _shakeThreshold = 10.0; // m/s^2

  @override
  void initState() {
    super.initState();
    _initLocation();
    _initShakeDetection();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitTerpiez) {
      _didInitTerpiez = true;
      _initTerpiez();
    }
  }

  void _initShakeDetection() {
    _accelerometerSubscription = accelerometerEventStream().listen((
      AccelerometerEvent event,
    ) {
      final double magnitude = math.sqrt(
        event.x * event.x + event.y * event.y + event.z * event.z,
      );

      // Trigger catch on shake if conditions are met
      if (magnitude >= _shakeThreshold &&
          distanceToClosest <= 10.0 &&
          !_isCatching &&
          locOfClosest != null) {
        _performCatch();
      }
    });
  }

  Future<void> _performCatch() async {
    if (_isCatching) return;

    setState(() {
      _isCatching = true;
    });

    try {
      final statisticsState = Provider.of<StatisticsState>(
        context,
        listen: false,
      );
      final redisController = Provider.of<RedisController>(
        context,
        listen: false,
      );
      final connectivityMonitor = Provider.of<ConnectivityMonitor>(
        context,
        listen: false,
      );

      // Check connectivity - only proceed if connected
      if (!connectivityMonitor.isConnected) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot catch: Not connected to Redis'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
        setState(() {
          _isCatching = false;
        });
        return;
      }

      // Play catch sound if enabled
      final pref = await SharedPreferences.getInstance();
      final soundEnabled = pref.getBool('soundEnabled') ?? true;
      if (soundEnabled) {
        try {
          await _audioPlayer.stop();
          await _audioPlayer.setVolume(1.0);
          await _audioPlayer.play(AssetSource('sounds/terpie_catch.mp3'));
        } catch (_) {}
      }

      final caughtLocation = locOfClosest!;
      final caughtId = terpieLocations[caughtLocation]!;

      await statisticsState.catchTerpie(
        redisController,
        caughtLocation,
        caughtId,
      );

      if (!mounted) return;

      // Show catch dialog
      final terpie = statisticsState.terpiez[caughtId];
      if (terpie != null) {
        await showCatchDialog(context, terpie);
      }

      await redisController.addBackup(statisticsState);

      if (!mounted) return;

      setState(() {
        terpieLocations.remove(caughtLocation);
        locOfClosest = null;
        _recalculateClosestDistance();
      });
      await pref.setInt('LastNearbyTerpieNotificationAt', 0);
      await cancelNearbyTerpieNotification();
      await scheduleImmediateProximityCheck();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error catching Terpie: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isCatching = false;
        });
      }
    }
  }

  void _recalculateClosestDistance() {
    if (_currPos == null || terpieLocations.isEmpty) {
      distanceToClosest = 0;
      locOfClosest = null;
      return;
    }

    double closestDistance = double.infinity;
    LatLng? closestLocation;
    for (LatLng point in terpieLocations.keys) {
      final dist = Geolocator.distanceBetween(
        _currPos!.latitude,
        _currPos!.longitude,
        point.latitude,
        point.longitude,
      );
      if (closestDistance > dist) {
        closestDistance = dist;
        closestLocation = point;
      }
    }

    distanceToClosest = closestDistance;
    locOfClosest = closestLocation;

    // Ask the background task to own OS notification delivery.
    final wasNotified = _proximityNotified;
    if (distanceToClosest <= 20.0) {
      if (!wasNotified) {
        _proximityNotified = true;
        scheduleImmediateProximityCheck();
      }
    } else if (distanceToClosest > 25.0) {
      _proximityNotified = false;
    }
  }

  Future<void> _initLocation() async {
    // Check and request for permission
    PermissionStatus status = await Permission.locationWhenInUse.status;
    if (!mounted) return;

    if (status.isDenied || status.isRestricted) {
      status = await Permission.locationWhenInUse.request();
      if (!mounted) return;
    }

    if (status.isPermanentlyDenied) {
      await openAppSettings();
      return;
    }

    await startProximityForegroundService();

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
    if (!mounted) return;

    setState(() {
      _currPos = LatLng(curr.latitude, curr.longitude);
      _recalculateClosestDistance();
    });

    // Get location stream
    _positionSubscription =
        Geolocator.getPositionStream(
          locationSettings: LocationSettings(accuracy: LocationAccuracy.high),
        ).listen((Position pos) {
          if (!mounted) return;
          setState(() {
            _currPos = LatLng(pos.latitude, pos.longitude);
            _recalculateClosestDistance();
          });
          if (_isMapReady) {
            _fitMapToBothPoints();
          }
        });
  }

  List<LatLng> _buildCirclePoints(LatLng center, int radius) {
    const int segments = 80;
    final List<LatLng> points = [];

    for (int i = 0; i <= segments; i++) {
      final double angle = 2 * math.pi * i / segments;
      final double dLat = (radius / 111320) * math.cos(angle);
      final double dLng =
          (radius / (111320 * math.cos(center.latitude * math.pi / 180))) *
          math.sin(angle);

      points.add(LatLng(center.latitude + dLat, center.longitude + dLng));
    }

    return points;
  }

  void _fitMapToBothPoints() {
    if (_currPos == null || locOfClosest == null) return;

    double latDiff = (_currPos!.latitude - locOfClosest!.latitude);
    double longDiff = (_currPos!.longitude - locOfClosest!.longitude);

    final newPoint = LatLng(
      (_currPos!.latitude + (latDiff)),
      _currPos!.longitude + (longDiff),
    );

    final bounds = LatLngBounds(newPoint, locOfClosest!);

    _controller.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(20.0),
        maxZoom: 19.0,
      ),
    );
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
      _recalculateClosestDistance();
    });
  }

  Widget _buildShakeIndicator(bool terpieInRange) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textWidth = constraints.maxWidth * 0.75;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: terpieInRange ? Colors.orange : Colors.grey[300],
                borderRadius: BorderRadius.circular(16),
                boxShadow: terpieInRange
                    ? [
                        BoxShadow(
                          color: Colors.orange.withAlpha(150),
                          blurRadius: 10,
                          spreadRadius: 2,
                        ),
                      ]
                    : [],
              ),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  SizedBox(
                    width: textWidth,
                    child: Text(
                      terpieInRange ? 'Terpie in range!' : 'Searching...',
                      style: TextStyle(
                        color: terpieInRange ? Colors.white : Colors.grey[700],
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (terpieInRange) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Shake your device to catch!',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Text(
                _isCatching
                    ? 'Catching...'
                    : 'Distance: ${distanceToClosest.toStringAsFixed(1)} m',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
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

    if (_currPos == null || !_terpiesLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    final bool terpieInRange =
        distanceToClosest <= 10.0 && locOfClosest != null;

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
                  padding: const EdgeInsets.all(10.0),
                  child: FlutterMap(
                    mapController: _controller,
                    options: MapOptions(
                      initialCenter: _currPos!,
                      initialZoom: 18.0,
                      keepAlive: true,
                      onMapReady: () {
                        _isMapReady = true;
                        _fitMapToBothPoints();
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'edu.umd.terpiez',
                        tileProvider: NetworkTileProvider(
                          cachingProvider: const DisabledMapCachingProvider(),
                        ),
                      ),
                      PolygonLayer(
                        polygons: [
                          // Accuracy circle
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
                          if (locOfClosest != null)
                            Marker(
                              point: locOfClosest!,
                              child: terpieInRange
                                  ? Icon(
                                      Icons.location_on_sharp,
                                      color: Colors.orange,
                                      size: 36,
                                    )
                                  : const Icon(Icons.location_on_sharp),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: _buildShakeIndicator(terpieInRange),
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
    _accelerometerSubscription?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }
}
