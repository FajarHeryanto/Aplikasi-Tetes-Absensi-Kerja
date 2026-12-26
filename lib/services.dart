// Penghubung ke GPS dan kamera iPhone.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import 'models.dart';

class DeviceProblem implements Exception {
  const DeviceProblem(this.message, {this.openSettings = false});
  final String message;
  final bool openSettings;
}

class DeviceService {
  final ImagePicker _picker = ImagePicker();

  Future<Fix> locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const DeviceProblem(
        'Layanan Lokasi mati. Nyalakan di Pengaturan > Privasi & Keamanan > '
        'Layanan Lokasi.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const DeviceProblem(
        'Tetes butuh izin lokasi untuk memastikan kamu di kantor.',
        openSettings: true,
      );
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return Fix(
        lat: p.latitude,
        lng: p.longitude,
        accuracy: p.accuracy,
        fake: p.isMocked,
      );
    } on TimeoutException {
      throw const DeviceProblem(
        'Lokasi belum ditemukan. Coba lagi di dekat jendela.',
      );
    } on LocationServiceDisabledException {
      throw const DeviceProblem('Layanan Lokasi mati. Nyalakan dulu.');
    }
  }

  /// Mengembalikan lokasi foto sementara, atau null kalau dibatalkan.
  Future<String?> takeSelfie() => _pick(ImageSource.camera);

  Future<String?> pickAttachment() => _pick(ImageSource.gallery);

  Future<String?> _pick(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1080,
        imageQuality: 80,
        preferredCameraDevice: CameraDevice.front,
        requestFullMetadata: false,
      );
      return file?.path;
    } on PlatformException catch (e) {
      final denied = e.code.contains('denied');
      throw DeviceProblem(
        denied
            ? 'Tetes butuh izin kamera dan foto untuk melanjutkan.'
            : 'Kamera tidak bisa dibuka di perangkat ini.',
        openSettings: denied,
      );
    }
  }

  Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }
}
