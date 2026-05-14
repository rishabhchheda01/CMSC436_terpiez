import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:redis/redis.dart';
import 'package:terpiez/redis_controller.dart';
import 'package:terpiez/terpie.dart';
import 'package:terpiez/file_handler.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StatisticsState extends ChangeNotifier {
  int terpiezCount = 0;
  DateTime? dateCreated;
  String? userId;
  Map<String, Terpie> terpiez = {};
  bool isReady = false;

  StatisticsState() {
    setVars();
  }

  Future<void> saveState() async {
    final pref = await SharedPreferences.getInstance();

    await pref.setString('UserId', userId ?? '');
    await pref.setString(
      'DateCreated',
      dateCreated?.toIso8601String() ?? DateTime.now().toIso8601String(),
    );
    await pref.setInt('TerpieCount', terpiezCount);

    final encodedTerpiez = terpiez.entries
        .map((e) => '${e.key}:${jsonEncode(e.value.toJson())}')
        .toList();

    await pref.setStringList('TerpieList', encodedTerpiez);
  }

  Future<void> clearData() async {
    userId = const Uuid().v4();
    dateCreated = DateTime.now();
    terpiezCount = 0;
    terpiez = <String, Terpie>{};
    await saveState();
    notifyListeners();
  }

  Future<void> setVars() async {
    final pref = await SharedPreferences.getInstance();

    final savedDate = pref.getString('DateCreated');
    if (savedDate != null) {
      userId = pref.getString('UserId');
      dateCreated = DateTime.tryParse(savedDate);
      terpiezCount = pref.getInt('TerpieCount') ?? 0;

      final savedTerpiez = pref.getStringList('TerpieList') ?? <String>[];
      terpiez = Map.fromEntries(
        savedTerpiez.map((s) {
          final splitAt = s.indexOf(':');
          if (splitAt == -1) {
            final terpie = Terpie.fromJson(
              jsonDecode(s) as Map<String, dynamic>,
            );
            return MapEntry(terpie.id, terpie);
          }

          final id = s.substring(0, splitAt);
          final encoded = s.substring(splitAt + 1);
          final terpie = Terpie.fromJson(
            jsonDecode(encoded) as Map<String, dynamic>,
          );
          return MapEntry(id, terpie);
        }),
      );
    } else {
      userId = const Uuid().v4();
      dateCreated = DateTime.now();
      terpiezCount = 0;
      terpiez = <String, Terpie>{};

      await saveState();
    }

    isReady = true;
    notifyListeners();
  }

  // TO_DO: Change this to add a terpie to the list too.
  void incrementTerpiezCount() async {
    terpiezCount = terpiezCount + 1;
    await saveState();
    notifyListeners();
  }

  Future<void> catchTerpie(
    RedisController controller,
    LatLng loc,
    String id,
  ) async {
    terpiezCount = terpiezCount + 1;

    if (terpiez.containsKey(id)) {
      terpiez[id] = terpiez[id]!.addToTerpie(
        terpiez[id]!,
        DateTime.timestamp(),
        loc,
      );
    } else {
      (Command, RedisConnection) redis = await controller.ensureConnected();
      final item = await redis.$1.send_object(['JSON.GET', 'terpiez', '.$id']);
      final data = jsonDecode(item);

      final name = data["name"];
      final description = data["description"];
      var thumbnailInfo = data['thumbnail'];
      var imageInfo = data['image'];
      final stats = Map<String, int>.from(data['stats']);

      String thumbRaw = await redis.$1.send_object([
        'JSON.GET',
        'images',
        '.$thumbnailInfo',
      ]);
      String imgRaw = await redis.$1.send_object([
        'JSON.GET',
        'images',
        '.$imageInfo',
      ]);

      final String thumbBase64 = jsonDecode(thumbRaw);
      final String imgBase64 = jsonDecode(imgRaw);

      final Uint8List thumb = _toImageBytes(thumbBase64, 'thumbnail');
      final Uint8List img = _toImageBytes(imgBase64, 'image');

      // Save images locally
      final thumbnailPath = await FileHandler.saveImage(id, thumb, 'thumbnail');
      final imagePath = await FileHandler.saveImage(id, img, 'full');

      terpiez[id] = Terpie(
        id,
        name,
        description,
        stats,
        [DateTime.timestamp()],
        [loc],
        imagePath: imagePath,
        thumbnailPath: thumbnailPath,
      );
      redis.$2.close();
    }

    await saveState();
    notifyListeners();
  }

  Uint8List _toImageBytes(Object? raw, String label) {
    if (raw is Uint8List) {
      return raw;
    }

    if (raw is List<int>) {
      return Uint8List.fromList(raw);
    }

    if (raw is String) {
      try {
        return base64Decode(raw);
      } catch (_) {
        throw FormatException(
          'Expected $label image bytes, got a String payload',
        );
      }
    }

    throw FormatException(
      'Expected $label image bytes, got ${raw.runtimeType}',
    );
  }
}
