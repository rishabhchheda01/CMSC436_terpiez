import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:math' as math;

class MapViewer extends StatefulWidget {
  const MapViewer({super.key});

  @override
  State<MapViewer> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapViewer> {
  final MapController _controller = MapController();
  bool _isMapReady = false;
  LatLng? _currPos;

  @override
  void initState() {
    super.initState();
    _initLocation();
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
    });

    // Get location stream
    Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((Position pos) {
      setState(() {
        _currPos = LatLng(pos.latitude, pos.longitude);
      });
      if (_isMapReady) {
        _controller.moveAndRotate(_currPos!, 19.5, 0.0);
      }
    });
  }

  List<LatLng> _buildCirclePoints(LatLng center, int radius) {
    const int segments = 60;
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

  @override
  Widget build(BuildContext context) {
    if (_currPos == null) {
      return const Expanded(child: Center(child: CircularProgressIndicator()));
    }

    return Expanded(
      child: FlutterMap(
        mapController: _controller,
        options: MapOptions(
          initialCenter: _currPos!,
          initialZoom: 17.0,
          keepAlive: true,
          onMapReady: () {
            _isMapReady = true;
          },
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'edu.umd.terpiez',
          ),
          PolygonLayer(
            polygons: [
              //Accuracy Cirle
              Polygon(
                points: _buildCirclePoints(_currPos!, 10),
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
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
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
            ],
          ),
        ],
      ),
    );
  }
}
