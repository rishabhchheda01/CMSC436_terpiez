import 'package:encrypt_shared_preferences/provider.dart';
import 'package:flutter/material.dart';

class RedisController extends ChangeNotifier {
  static const String _storageKey = 'slgiuebjvcodalvf';

  bool redisCreds = false;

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

  Future<bool> saveCreds(String user, String pass) async {
    if (user.isEmpty || pass.isEmpty) {
      notifyListeners();
      return false;
    }

    await EncryptedSharedPreferences.initialize(_storageKey);
    final pref = EncryptedSharedPreferences.getInstance();
    await pref.setString('user', user);
    await pref.setString('pass', pass);

    redisCreds = true;
    notifyListeners();
    return redisCreds;
  }
}
