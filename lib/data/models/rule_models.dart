// 규칙·제도 API 응답 모델
// 실제로는 문서함과 같은 "doc" 리소스를 써요 (GET /docs, /docs/{slug}, /docs/{slug}/history).
// "rule" 리소스는 서버에 조회만 있고 등록/수정 API가 없어서, 규칙 개정 기능은 "doc"(type=RULE) 쪽으로 붙였어요.
// 서버 payload가 자유 형식이라, 자주 쓰일 법한 키를 방어적으로 꺼내 써요.

String _str(dynamic v) => v?.toString() ?? '';

List<Map<String, dynamic>> _mapList(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

class RuleItem {
  final String id; // = doc의 slug
  final String title;
  final String category;
  final String department; // = doc의 owner
  final String version;
  final String content; // = doc의 copy
  final String effectiveDate;
  final String revisedDate; // = doc의 date(마지막 등록/개정 시각)
  final Map<String, dynamic> raw;

  const RuleItem({
    required this.id,
    required this.title,
    required this.category,
    required this.department,
    required this.version,
    required this.content,
    required this.effectiveDate,
    required this.revisedDate,
    required this.raw,
  });

  factory RuleItem.fromJson(Map<String, dynamic> json) {
    String pick(List<String> keys) {
      for (final k in keys) {
        final v = json[k];
        if (v != null && v.toString().trim().isNotEmpty) return v.toString();
      }
      return '';
    }

    return RuleItem(
      id: pick(['slug', 'id']),
      title: pick(['title', 'name']),
      category: pick(['category']),
      department: pick(['owner', 'department', 'dept']),
      version: pick(['version']),
      content: pick(['copy', 'content', 'body', 'description']),
      effectiveDate: pick(['effective', 'effectiveAt', 'effectiveDate']),
      // 'revised'는 불리언 플래그(개정 여부)라서 날짜로 쓰면 안 돼요 — 'date'(마지막 등록/개정 시각)를 써요.
      revisedDate: pick(['date', 'updatedAt']),
      raw: json,
    );
  }

  bool get isUpcoming {
    final d = DateTime.tryParse(effectiveDate);
    if (d == null) return false;
    return d.isAfter(DateTime.now());
  }

  bool get isRecentlyRevised {
    final d = DateTime.tryParse(revisedDate);
    if (d == null) return false;
    return !isUpcoming && DateTime.now().difference(d).inDays <= 14;
  }

  String get statusLabel {
    if (isUpcoming) return '시행 예정';
    if (isRecentlyRevised) return '최근 개정';
    return '시행 중';
  }
}

class RuleListResult {
  final List<RuleItem> items;
  final int totalCount;
  final List<String> categories;

  const RuleListResult({required this.items, required this.totalCount, required this.categories});

  /// GET /docs 는 "list"가 아니라 "items"로 내려주고, categories 집계도 안 해줘서 여기서 직접 뽑아요.
  factory RuleListResult.fromJson(Map<String, dynamic> json) {
    final items = _mapList(json['items']).map(RuleItem.fromJson).toList();
    final categories = {
      for (final item in items)
        if (item.category.isNotEmpty) item.category,
    }.toList()
      ..sort();
    return RuleListResult(
      items: items,
      totalCount: items.length,
      categories: categories,
    );
  }
}

/// GET /docs/{slug}/history 한 줄 — {ver, date, who, note}
class RuleRevisionEntry {
  final String ver;
  final String date;
  final String who;
  final String note;

  const RuleRevisionEntry({required this.ver, required this.date, required this.who, required this.note});

  factory RuleRevisionEntry.fromJson(Map<String, dynamic> json) => RuleRevisionEntry(
    ver: _str(json['ver'] ?? json['version']),
    date: _str(json['date']),
    who: _str(json['who']),
    note: _str(json['note']),
  );
}