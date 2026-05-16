import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class FileHandler {
  /// Get the app's persistent data directory for storing Terpiez files
  static Future<Directory> _getTerpiezDataDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final terpiezDir = Directory('${appDir.path}/terpiez_images');
    if (!await terpiezDir.exists()) {
      await terpiezDir.create(recursive: true);
    }
    debugPrint(terpiezDir.toString());
    return terpiezDir;
  }

  /// Save image bytes to local file
  /// Returns the file path
  static Future<String> saveImage(
    String terpieId,
    Uint8List imageBytes,
    String imageType, // 'thumbnail' or 'full'
  ) async {
    final dir = await _getTerpiezDataDir();
    final fileName = 'terpie_${terpieId}_$imageType.png';
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(imageBytes);
    return file.path;
  }

  /// Load image bytes from local file
  static Future<Uint8List?> loadImage(String? imagePath) async {
    if (imagePath == null || imagePath.isEmpty) return null;
    try {
      final file = File(imagePath);
      if (await file.exists()) {
        return await file.readAsBytes();
      }
    } catch (e) {
      debugPrint('Error loading image from $imagePath: $e');
    }
    return null;
  }

  /// Save all Terpiez metadata to a JSON file
  static Future<void> saveTerpiezMetadata(Map<String, dynamic> metadata) async {
    final dir = await _getTerpiezDataDir();
    final file = File('${dir.path}/terpiez_metadata.json');
    await file.writeAsString(metadata.toString());
  }

  /// Load Terpiez metadata from JSON file
  static Future<Map<String, dynamic>?> loadTerpiezMetadata() async {
    try {
      final dir = await _getTerpiezDataDir();
      final file = File('${dir.path}/terpiez_metadata.json');
      if (await file.exists()) {
        final contents = await file.readAsString();
        return contents as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('Error loading Terpiez metadata: $e');
    }
    return null;
  }

  /// Check if image file exists locally
  static Future<bool> imageExists(String? imagePath) async {
    if (imagePath == null || imagePath.isEmpty) return false;
    try {
      final file = File(imagePath);
      return await file.exists();
    } catch (e) {
      return false;
    }
  }

  /// Delete image file
  static Future<void> deleteImage(String? imagePath) async {
    if (imagePath == null || imagePath.isEmpty) return;
    try {
      final file = File(imagePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('Error deleting image at $imagePath: $e');
    }
  }

  /// Get the Terpiez data directory path
  static Future<String> getTerpiezDirPath() async {
    final dir = await _getTerpiezDataDir();
    return dir.path;
  }
}
