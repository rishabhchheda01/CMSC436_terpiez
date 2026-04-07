import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:terpiez/terpie.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StatisticsState extends ChangeNotifier {
  int terpiezCount = 0;
  int? dayCreated;
  String? userId;
  List<Terpie> terpiez = [];
  bool isReady = false;

  StatisticsState() {
    setVars();
  }

  Future<void> saveState() async {
    final pref = await SharedPreferences.getInstance();

    await pref.setString('UserId', userId ?? '');
    await pref.setInt('DayCreated', dayCreated ?? DateTime.now().day);
    await pref.setInt('TerpieCount', terpiezCount);

    final encodedTerpiez = terpiez.map((t) => jsonEncode(t.toJson())).toList();

    await pref.setStringList('TerpieList', encodedTerpiez);
  }

  Future<void> setVars() async {
    final pref = await SharedPreferences.getInstance();

    final savedDay = pref.getInt('DayCreated');
    if (savedDay != null) {
      userId = pref.getString('UserId');
      dayCreated = savedDay;
      terpiezCount = pref.getInt('TerpieCount') ?? 0;

      final savedTerpiez = pref.getStringList('TerpieList') ?? <String>[];
      terpiez = savedTerpiez
          .map((s) => Terpie.fromJson(jsonDecode(s) as Map<String, dynamic>))
          .toList();
    } else {
      userId = const Uuid().v4();
      dayCreated = DateTime.now().day;
      terpiezCount = 0;
      terpiez = <Terpie>[];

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
}
