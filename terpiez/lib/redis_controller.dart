import 'dart:convert';
import 'package:encrypt_shared_preferences/provider.dart';
import 'package:flutter/material.dart';
import 'package:redis/redis.dart';
import 'package:terpiez/statistics_state.dart';

class RedisController extends ChangeNotifier {
  static const String _storageKey = 'slgiuebjvcodalvf';

  bool redisCreds = false;
  RedisConnection? _conn;

  final _formKey = GlobalKey<FormState>();
  String user = "";
  String pass = "";

  Future<void> getCredentials(BuildContext context) async {
    await loadCreds();

    if (redisCreds == false) {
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
                      // obscureText: true,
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
                    Navigator.of(context).pop();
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

  Future<Command> ensureConnected() async {
    final creds = await _readStoredCreds();

    _conn?.close();
    final conn = RedisConnection();
    _conn = conn;
    final command = await conn.connect('cmsc436-0101-redis.cs.umd.edu', 6380);

    await command.send_object(['AUTH', creds.user, creds.pass]);
    await command.send_nothing();

    return command;
  }

  Future<void> addBackup(StatisticsState stats) async {
    Command comm = await ensureConnected();
    final creds = await _readStoredCreds();

    final backup = {stats.userId: stats.terpiez};

    final jsonStr = jsonEncode(backup);

    comm.send_object(["JSON.SET", creds.user, '.', jsonStr]);
  }

  @override
  void dispose() {
    _conn?.close();
    super.dispose();
  }
}
