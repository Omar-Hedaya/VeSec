import 'dart:convert';

import 'package:localsend_app/provider/persistence_provider.dart';

/// Post-update silent health check validating persisted JSON schemas so malformed
/// entries never crash the app after an upgrade.
class SchemaHealthCheckHelper {
  SchemaHealthCheckHelper._();

  static Future<void> run(PersistenceService persistence) async {
    Future<void> validateJsonObject(String? raw, Future<void> Function(String) repair) async {
      if (raw == null || raw.isEmpty) return;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) await repair('{}');
      } catch (_) {
        await repair('{}');
      }
    }

    Future<void> validateJsonArray(String? raw, Future<void> Function(String) repair) async {
      if (raw == null || raw.isEmpty) return;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! List) await repair('[]');
      } catch (_) {
        await repair('[]');
      }
    }

    await validateJsonObject(persistence.getChatThreadsJson(), persistence.setChatThreadsJson);
    await validateJsonArray(persistence.getScheduledSendsJson(), persistence.setScheduledSendsJson);
    await validateJsonArray(persistence.getDeviceGroupsJson(), persistence.setDeviceGroupsJson);
    await validateJsonArray(persistence.getSavedBookmarksJson(), persistence.setSavedBookmarksJson);
    await validateJsonArray(persistence.getChatRoomsJson(), persistence.setChatRoomsJson);
  }
}
