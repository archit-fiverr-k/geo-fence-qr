import 'dart:math';
import 'package:flutter/services.dart';
import '../storage/secure_storage.dart';

/// A stable identifier for this phone, sent with every attendance scan so the
/// server can allow only one student per phone per class.
class DeviceIdService {
  DeviceIdService._();
  static final DeviceIdService instance = DeviceIdService._();

  static const _channel = MethodChannel('attendance/device');
  static const _keyFallback = 'device_id_fallback';

  String? _cached;

  Future<String> get id async {
    if (_cached != null) return _cached!;
    String? value;
    try {
      final androidId = await _channel.invokeMethod<String>('androidId');
      if (androidId != null && androidId.isNotEmpty) value = 'a:$androidId';
    } catch (_) {
      // Not Android, or the channel is unavailable: use the stored fallback.
    }
    value ??= await _fallback();
    return _cached = value;
  }

  /// A random id kept in secure storage. Survives sign-out (not cleared by clearAll).
  Future<String> _fallback() async {
    final storage = SecureStorageService.instance;
    final existing = await storage.read(_keyFallback);
    if (existing != null && existing.isNotEmpty) return existing;
    final rnd = Random.secure();
    final hex = List.generate(16, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    final created = 'r:$hex';
    await storage.write(_keyFallback, created);
    return created;
  }
}
