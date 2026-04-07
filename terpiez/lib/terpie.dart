import 'package:latlong2/latlong.dart';

class Terpie {
  Terpie(this.id, this.name, this.timestamp, this.location);

  String id;
  String name;
  DateTime timestamp;
  LatLng location;

  factory Terpie.fromJson(Map<String, dynamic> json) {
    final loc = json['location'] as Map<String, dynamic>;
    return Terpie(
      json['id'] as String,
      json['name'] as String,
      DateTime.parse(json['timestamp'] as String),
      LatLng((loc['lat'] as num).toDouble(), (loc['lng'] as num).toDouble()),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'timestamp': timestamp.toIso8601String(),
    'location': {'lat': location.latitude, 'lng': location.longitude},
  };
}
