import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionState extends ChangeNotifier {
  PermissionStatus permission = PermissionStatus.denied;
  bool serviceEnabled = false;

  Future<void> init() async {
    permission = await Permission.locationWhenInUse.status;
    final service = await Permission.locationWhenInUse.serviceStatus;
    serviceEnabled = service == ServiceStatus.enabled;
    notifyListeners();
  }

  Future<void> request() async {
    permission = await Permission.locationWhenInUse.request();
    final service = await Permission.locationWhenInUse.serviceStatus;
    serviceEnabled = service == ServiceStatus.enabled;
    notifyListeners();
  }

  void openSettings() => openAppSettings();
}
