import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

class Terpie {
  Terpie(
    this.id,
    this.name,
    this.description,
    this.image,
    this.thumbnail,
    this.stats,
    this.timestamps,
    this.locations, {
    this.imageBytes,
    this.thumbnailBytes,
  });

  String id;
  String name;
  String description;
  Image image;
  Image thumbnail;
  Uint8List? imageBytes;
  Uint8List? thumbnailBytes;
  Map<String, int> stats;
  List<DateTime> timestamps;
  List<LatLng> locations;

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

    // Deserialize image bytes from base64
    Uint8List? imageBytes;
    Image? imageWidget;
    if (json['imageBytes'] is String) {
      imageBytes = base64Decode(json['imageBytes'] as String);
      imageWidget = Image.memory(imageBytes, fit: BoxFit.cover);
    }

    Uint8List? thumbnailBytes;
    Image? thumbnailWidget;
    if (json['thumbnailBytes'] is String) {
      thumbnailBytes = base64Decode(json['thumbnailBytes'] as String);
      thumbnailWidget = Image.memory(thumbnailBytes, fit: BoxFit.cover);
    }

    return Terpie(
      json['id'] as String,
      json['name'] as String,
      (json['description'] ?? '').toString(),
      imageWidget ?? Image.memory(Uint8List(0), fit: BoxFit.cover),
      thumbnailWidget ?? Image.memory(Uint8List(0), fit: BoxFit.cover),
      stats,
      timestamps,
      locations,
      imageBytes: imageBytes,
      thumbnailBytes: thumbnailBytes,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'imageBytes': imageBytes != null ? base64Encode(imageBytes!) : null,
    'thumbnailBytes': thumbnailBytes != null
        ? base64Encode(thumbnailBytes!)
        : null,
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
