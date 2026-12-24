import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:tronclass/data/changke_client.dart';
import 'package:tronclass/data/model/tron_org.dart';
import 'package:tronclass/data/org_store.dart';
import 'package:tronclass/data/service/tronclass.dart';
import 'package:tronclass/full/config/full_mode_config.dart';
import 'package:tronclass/full/data/tron_full_models.dart';


part 'api/profile_and_courses_api.dart';
part 'api/modules_and_assessments_api.dart';
part 'api/scores_and_interactions_api.dart';

/// 畅课完整功能 API 服务层（基于 apk-c 逆向契约，直接复用 `ChangkeClient` 多账号会话）。
abstract class _TronFullApiBase {
  _TronFullApiBase({Dio? dio, TronOrg? org}) : _dio = dio, _org = org;

  final Dio? _dio;
  final TronOrg? _org;

  Dio get _client => _dio ?? ChangkeClient.instance.dio;
  TronOrg get _currentOrg => _org ?? AppOrg.current;

  String get _apiBase => _currentOrg.apiUrl.endsWith('/')
      ? _currentOrg.apiUrl.substring(0, _currentOrg.apiUrl.length - 1)
      : _currentOrg.apiUrl;

  String get _ntfBase {
    final raw = _currentOrg.ntfUrl;
    if (raw != null && raw.isNotEmpty) {
      return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
    }
    return '$_apiBase/ntf';
  }

  String _url(String path) => '$_apiBase$path';

  static const String _myCoursesFields =
      'id,name,second_name,course_code,department(id,name),grade(id,name),'
      'klass(id,name),assistants(id),instructor_assistants(id),course_type,'
      'cover,start_date,end_date,academic_year(id,name),semester(id,name),'
      'credit,compulsory,archived,instructors(id,name,email,avatar_small_url),'
      'course_attributes(teaching_class_name,data)';

  void _checkAuth(Response resp) {
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw const TronClassAuthExpiredException();
    }
  }

  Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String && data.isNotEmpty) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return const {};
  }

  List<Map<String, dynamic>> _extractList(Object? data, List<String> keys) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    final map = _asMap(data);
    for (final k in keys) {
      final value = map[k];
      if (value is List) {
        return value
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return const [];
  }

}

/// 畅课完整功能 API 服务层（基于 apk-c 逆向契约，直接复用 `ChangkeClient` 多账号会话）。
class TronFullApiService extends _TronFullApiBase
    with
        _TronProfileAndCoursesApi,
        _TronModulesAndAssessmentsApi,
        _TronScoresAndInteractionsApi {
  TronFullApiService({super.dio, super.org});
}
