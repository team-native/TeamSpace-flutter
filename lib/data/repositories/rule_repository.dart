import 'package:teamspace/core/network/api_client.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/models/rule_models.dart';

/// 규칙·제도 화면이 쓰는 API.
/// "rule" 리소스(GET /rules)는 조회만 있고 등록·수정이 안 돼서,
/// 실제로는 문서함과 같은 "doc" 리소스(type=RULE)를 읽고 써요.
class RuleRepository {
  RuleRepository._();
  static final RuleRepository instance = RuleRepository._();

  /// GET /docs?type=RULE&category=&q=
  Future<RuleListResult> getRules({String? category, String? keyword}) async {
    final data = await ApiClient.instance.get(
      '/docs',
      query: {
        'type': 'RULE',
        if (category != null && category.isNotEmpty) 'category': category,
        if (keyword != null && keyword.isNotEmpty) 'q': keyword,
        'limit': 100,
      },
    );
    return RuleListResult.fromJson(_asMap(data));
  }

  /// GET /docs/{slug}
  Future<RuleItem> getRule(String slug) async {
    final data = await ApiClient.instance.get('/docs/$slug');
    return RuleItem.fromJson(_asMap(data));
  }

  /// GET /docs/{slug}/history — 개정 이력 목록(최신순)
  Future<List<RuleRevisionEntry>> getRuleHistory(String slug) async {
    final data = await ApiClient.instance.get('/docs/$slug/history');
    final map = _asMap(data);
    final list = map['items'];
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => RuleRevisionEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// GET /docs/{slug}/history?version= — 특정 개정 시점의 문서 스냅샷(이전 내용 비교용)
  Future<RuleItem> getRuleRevisionSnapshot(String slug, String version) async {
    final data = await ApiClient.instance.get(
      '/docs/$slug/history',
      query: {'version': version},
    );
    return RuleItem.fromJson(_asMap(data));
  }

  /// POST /docs/{slug}/read — 열람(읽음) 확인
  Future<void> markRuleRead(String slug) async {
    await ApiClient.instance.post('/docs/$slug/read');
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const ApiException('서버 응답 형식이 올바르지 않아요.');
  }
}