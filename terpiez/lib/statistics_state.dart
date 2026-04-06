import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StatisticsState extends ChangeNotifier {
  int terpiezCount = 0;
  int? dayCreated;
  String? userId;
  bool isReady = false;

  StatisticsState() {
    setVars();
  }

  Future<void> setVars() async {
    SharedPreferences pref = await SharedPreferences.getInstance();
    if (pref.getInt("DayCreated") != null) {
      userId = pref.getString("UserId");
      dayCreated = pref.getInt("DayCreated")!;
    } else {
      userId = const Uuid().v4();
      dayCreated = DateTime.now().day;

      pref.setString("UserId", userId!);
      pref.setInt("DayCreated", dayCreated!);
    }

    isReady = true;
    notifyListeners();
  }

  void incrementTerpiezCount() {
    terpiezCount = terpiezCount + 1;
    notifyListeners();
  }
}
