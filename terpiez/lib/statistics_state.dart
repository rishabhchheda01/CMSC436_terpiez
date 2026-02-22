import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

class StatisticsState extends ChangeNotifier {
  int terpiezCount = 0;
  var daysActive = DateTime.now();
  final String userId = Uuid().v4();

  void incrementTerpiezCount() {
    terpiezCount = terpiezCount + 1;
    notifyListeners();
  }
}
