import 'package:flutter/foundation.dart';

import '../state/models.dart';
import 'api_client.dart';

class ScanService {
  const ScanService(this.api);

  final ApiClient api;

  static bool get cameraSupported =>
      kIsWeb ||
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.macOS => true,
        _ => false,
      };

  Future<Item?> lookup(String code) async {
    final rows =
        await api.get('/items', query: {'barcode': code}) as List<dynamic>;
    if (rows.isNotEmpty) {
      return Item.fromJson(rows.first as Map<String, dynamic>);
    }
    final bySku = await api.get('/items', query: {'q': code}) as List<dynamic>;
    for (final row in bySku) {
      final item = Item.fromJson(row as Map<String, dynamic>);
      if (item.sku.toLowerCase() == code.toLowerCase()) return item;
    }
    return null;
  }
}
