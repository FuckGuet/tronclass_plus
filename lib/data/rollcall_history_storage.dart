import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/get_storage.dart';
import 'package:tronclass/data/org_store.dart';

class RollcallHistoryType {
  RollcallHistoryType._();

  static const qr = 'qr';
  static const number = 'number';
  static const radar = 'radar';

  static String labelOf(String type) {
    switch (type) {
      case qr:
        return '二维码签到';
      case number:
        return '数字签到';
      case radar:
        return '雷达签到';
      default:
        return '签到';
    }
  }
}

class RollcallHistoryEntry {
  const RollcallHistoryEntry({
    required this.id,
    required this.type,
    required this.rollcallId,
    required this.success,
    required this.message,
    required this.username,
    required this.orgName,
    required this.createdAt,
    this.detail,
  });

  final String id;
  final String type;
  final String rollcallId;
  final bool success;
  final String message;
  final String username;
  final String orgName;
  final DateTime createdAt;
  final String? detail;

  String get typeLabel => RollcallHistoryType.labelOf(type);

  Map<String, dynamic> toMap() => {
    'id': id,
    'type': type,
    'rollcallId': rollcallId,
    'success': success,
    'message': message,
    'username': username,
    'orgName': orgName,
    'createdAt': createdAt.toIso8601String(),
    if (detail != null && detail!.isNotEmpty) 'detail': detail,
  };

  factory RollcallHistoryEntry.fromMap(Map<String, dynamic> map) {
    return RollcallHistoryEntry(
      id: '${map['id'] ?? ''}',
      type: '${map['type'] ?? ''}',
      rollcallId: '${map['rollcallId'] ?? ''}',
      success: map['success'] == true,
      message: '${map['message'] ?? ''}',
      username: '${map['username'] ?? ''}',
      orgName: '${map['orgName'] ?? ''}',
      createdAt:
          DateTime.tryParse('${map['createdAt'] ?? ''}') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      detail: map['detail'] as String?,
    );
  }
}

class RollcallHistoryStorage {
  RollcallHistoryStorage._();

  static const int maxEntries = 100;

  static List<RollcallHistoryEntry> loadAll() {
    final raw =
        getStorage.read<List<dynamic>>(GetStorageKeys.rollcallHistory) ?? [];
    return raw
        .whereType<Map>()
        .map((e) => RollcallHistoryEntry.fromMap(Map<String, dynamic>.from(e)))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  static Future<void> record({
    required String type,
    required String rollcallId,
    required bool success,
    required String message,
    String? detail,
    String? username,
    String? orgName,
    DateTime? createdAt,
  }) async {
    final timestamp = createdAt ?? DateTime.now();
    final entry = RollcallHistoryEntry(
      id: '${timestamp.microsecondsSinceEpoch}_$rollcallId',
      type: type,
      rollcallId: rollcallId,
      success: success,
      message: message,
      username: username ?? ChangkeClient.instance.username,
      orgName: orgName ?? AppOrg.current.orgName,
      createdAt: timestamp,
      detail: detail,
    );

    final list = loadAll();
    list.insert(0, entry);
    if (list.length > maxEntries) {
      list.removeRange(maxEntries, list.length);
    }
    await _persist(list);
  }

  static Future<void> removeById(String id) async {
    final list = loadAll()..removeWhere((e) => e.id == id);
    await _persist(list);
  }

  static Future<void> clear() async {
    await getStorage.remove(GetStorageKeys.rollcallHistory);
  }

  static Future<void> _persist(List<RollcallHistoryEntry> list) async {
    await getStorage.write(
      GetStorageKeys.rollcallHistory,
      list.map((e) => e.toMap()).toList(),
    );
  }
}
