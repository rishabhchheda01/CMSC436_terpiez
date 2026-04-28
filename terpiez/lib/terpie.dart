import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:terpiez/file_handler.dart';

class Terpie {
  Terpie(
    this.id,
    this.name,
    this.description,
    this.stats,
    this.timestamps,
    this.locations, {
    this.imagePath,
    this.thumbnailPath,
  });

  String id;
  String name;
  String description;
  String? imagePath;
  String? thumbnailPath;
  Map<String, int> stats;
  List<DateTime> timestamps;
  List<LatLng> locations;

  /// Get Image widget from thumbnail file, or empty placeholder if not available
  Future<Image> getThumbnailImage() async {
    if (thumbnailPath != null) {
      final bytes = await FileHandler.loadImage(thumbnailPath);
      if (bytes != null) {
        return Image.memory(bytes, fit: BoxFit.cover);
      }
    }
    return Image.memory(Uint8List(0), fit: BoxFit.cover);
  }

  /// Get Image widget from full image file, or empty placeholder if not available
  Future<Image> getFullImage() async {
    if (imagePath != null) {
      final bytes = await FileHandler.loadImage(imagePath);
      if (bytes != null) {
        return Image.memory(bytes, fit: BoxFit.cover);
      }
    }
    return Image.memory(Uint8List(0), fit: BoxFit.cover);
  }

  factory Terpie.fromJson(Map<String, dynamic> json) {
    final rawTimestampData = json['timestamps'];
    final rawTimestamps = rawTimestampData is List
        ? rawTimestampData
        : (rawTimestampData == null ? const [] : <dynamic>[rawTimestampData]);
    final timestamps = rawTimestamps
        .map((t) => DateTime.parse(t.toString()))
        .toList();

    final rawLocations = json['locations'] as List?;
    final locations = (rawLocations ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (loc) => LatLng(
            (loc['lat'] as num).toDouble(),
            ((loc['lon'] ?? loc['lng']) as num).toDouble(),
          ),
        )
        .toList();

    final rawStats = json['stats'] as Map<String, dynamic>?;
    final stats = (rawStats ?? const <String, dynamic>{}).map(
      (k, v) => MapEntry(k, (v as num).toInt()),
    );

    return Terpie(
      json['id'] as String,
      json['name'] as String,
      (json['description'] ?? '').toString(),
      stats,
      timestamps,
      locations,
      imagePath: json['imagePath'] as String?,
      thumbnailPath: json['thumbnailPath'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'imagePath': imagePath,
    'thumbnailPath': thumbnailPath,
    'stats': stats,
    'timestamps': timestamps.map((t) => t.toIso8601String()).toList(),
    'locations': locations
        .map(
          (loc) => <String, double>{'lat': loc.latitude, 'lon': loc.longitude},
        )
        .toList(),
  };

  Terpie addToTerpie(Terpie terpie, DateTime timestamp, LatLng loc) {
    terpie.timestamps.add(timestamp);
    terpie.locations.add(loc);

    return terpie;
  }
}
