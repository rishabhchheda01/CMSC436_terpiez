import 'dart:async';
import 'dart:convert';
import 'package:encrypt_shared_preferences/provider.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:redis/redis.dart';
import 'package:terpiez/statistics_state.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

class RedisController extends ChangeNotifier {
  static const String _storageKey = 'slgiuebjvcodalvf';
  static const Duration _connectionTimeout = Duration(seconds: 1);

  bool redisCreds = false;
  RedisConnection? _conn;

  final _formKey = GlobalKey<FormState>();
  String user = "";
  String pass = "";

  Map<LatLng, String> terpiezLocations = {};

  Map<LatLng, String> getTerpieLocs() {
    return terpiezLocations;
  }

  Future<void> loadTerpieLocs() async {
    if (terpiezLocations.isNotEmpty) {
      return;
    }
    final redis = await ensureConnected();

    try {
      final raw = await redis.$1.send_object(['JSON.GET', 'locations', '.']);
      final decoded = jsonDecode(raw);

      if (decoded is! List) {
        throw FormatException("Expected JSON Array");
      }

      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        final id = item['id']?.toString();
        final lat = (item['lat'] as num?)?.toDouble();
        final lon = (item['lon'] as num?)?.toDouble();

        if (id == null || lat == null || lon == null) continue;
        terpiezLocations[LatLng(lat, lon)] = id;
      }
      // persist to local file so background tasks can access
      try {
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/terpie_locations.json');
        final entries = terpiezLocations.entries
            .map(
              (e) => {
                'id': e.value,
                'lat': e.key.latitude,
                'lon': e.key.longitude,
              },
            )
            .toList();
        await file.writeAsString(jsonEncode(entries));
      } catch (_) {}
    } finally {
      redis.$2.close();
    }
  }

  Future<void> clearCachedTerpieLocations() async {
    terpiezLocations.clear();
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/terpie_locations.json');
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> getCredentials(BuildContext context) async {
    await loadCreds();

    if (redisCreds == false) {
      if (!context.mounted) return;
      await _showCredentialsDialog(context);
    }
  }

  Future<void> _showCredentialsDialog(BuildContext context) async {
    await showDialog<void>(
      barrierDismissible: false,
      context: context,
      builder: (dialogContext) {
        return SimpleDialog(
          title: const Text("Enter Redis Credentials"),
          children: [
            Padding(
              padding: EdgeInsets.all(30.0),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      decoration: const InputDecoration(hintText: "User name:"),
                      validator: (value) {
                        if (null == value || value.isEmpty) {
                          return "Required";
                        }
                        return null;
                      },
                      onSaved: (username) {
                        user = username ?? "";
                      },
                    ),
                    TextFormField(
                      obscureText: true,
                      decoration: const InputDecoration(hintText: "Password:"),
                      validator: (value) {
                        if (null == value || value.isEmpty) {
                          return "Required";
                        }
                        return null;
                      },
                      onSaved: (password) {
                        pass = password ?? "";
                      },
                    ),
                  ],
                ),
              ),
            ),
            Center(
              child: SimpleDialogOption(
                child: const Text("Submit"),
                onPressed: () async {
                  if (_formKey.currentState!.validate()) {
                    _formKey.currentState!.save();
                    await _saveCreds(user, pass);
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Future<({String user, String pass})> _readStoredCreds() async {
    await EncryptedSharedPreferences.initialize(_storageKey);
    final pref = EncryptedSharedPreferences.getInstance();
    final user = pref.getString('user')?.trim();
    final pass = pref.getString('pass')?.trim();

    if (user == null || pass == null || user.isEmpty || pass.isEmpty) {
      throw Exception('Redis credentials not set');
    }

    return (user: user, pass: pass);
  }

  Future<bool> loadCreds() async {
    await EncryptedSharedPreferences.initialize(_storageKey);
    final pref = EncryptedSharedPreferences.getInstance();
    final user = pref.getString('user');
    final pass = pref.getString('pass');

    redisCreds =
        user != null && user.isNotEmpty && pass != null && pass.isNotEmpty;
    notifyListeners();
    return redisCreds;
  }

  Future<bool> _saveCreds(String user, String pass) async {
    final cleanedUser = user.trim();
    final cleanedPass = pass.trim();

    if (cleanedUser.isEmpty || cleanedPass.isEmpty) {
      notifyListeners();
      return false;
    }

    await EncryptedSharedPreferences.initialize(_storageKey);
    final pref = EncryptedSharedPreferences.getInstance();
    await pref.setString('user', cleanedUser);
    await pref.setString('pass', cleanedPass);

    redisCreds = true;
    notifyListeners();
    return redisCreds;
  }

  Future<(Command, RedisConnection)> ensureConnected() async {
    final redis = await _connectAndAuthenticate();

    _conn?.close();
    _conn = redis.$2;
    return redis;
  }

  Future<bool> probeConnection() async {
    try {
      final redis = await _connectAndAuthenticate();
      redis.$2.close();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<(Command, RedisConnection)> _connectAndAuthenticate() async {
    final creds = await _readStoredCreds();

    final conn = RedisConnection();
    try {
      final command = await conn
          .connect('cmsc436-0101-redis.cs.umd.edu', 6380)
          .timeout(
            _connectionTimeout,
            onTimeout: () {
              throw TimeoutException('Connection timeout');
            },
          );

      await command
          .send_object(['AUTH', creds.user, creds.pass])
          .timeout(
            _connectionTimeout,
            onTimeout: () {
              throw TimeoutException('Connection timeout');
            },
          );
      await command.send_nothing()!.timeout(
        _connectionTimeout,
        onTimeout: () {
          throw TimeoutException('Connection timeout');
        },
      );

      return (command, conn);
    } catch (_) {
      conn.close();
      rethrow;
    }
  }

  Future<void> addBackup(StatisticsState stats) async {
    final redis = await ensureConnected();
    final creds = await _readStoredCreds();

    final backup = {stats.userId: stats.terpiez};

    final jsonStr = jsonEncode(backup);

    try {
      await redis.$1.send_object(["JSON.SET", creds.user, '.', jsonStr]);
    } finally {
      redis.$2.close();
    }
  }

  @override
  void dispose() {
    _conn?.close();
    super.dispose();
  }
}
