import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';

/// LLM JSON 응답 파싱 로직 단위 테스트
///
/// capture_page.dart의 _parseResults() 메서드와 동일한 파싱 로직 검증.
/// LLM 응답에서 JSON 추출 → 도메인/요약/신뢰도/데이터 파싱 전체 플로우.

// ─── 파싱 모델 ──────────────────────────────────────────────────
class ParsedCapture {
  final String domain;
  final String summary;
  final double confidence;
  final Map<String, dynamic> data;

  const ParsedCapture({
    required this.domain,
    required this.summary,
    required this.confidence,
    required this.data,
  });
}

// ─── 소스와 동일한 파싱 함수 _parseResults ───────────────────────
List<ParsedCapture> parseResults(String response) {
  try {
    final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(response);
    if (jsonMatch == null) return [];
    final decoded = jsonDecode(jsonMatch.group(0)!);
    final captures = decoded['captures'] as List<dynamic>? ?? [];
    return captures.map((item) {
      return ParsedCapture(
        domain: item['domain'] as String? ?? '메모',
        summary: item['summary'] as String? ?? '',
        confidence: (item['confidence'] as num?)?.toDouble() ?? 0.5,
        data: Map<String, dynamic>.from(item['data'] as Map? ?? {}),
      );
    }).toList();
  } catch (e) {
    return [
      ParsedCapture(
        domain: '메모',
        summary: response,
        confidence: 0.5,
        data: {'raw': response},
      )
    ];
  }
}

void main() {
  // ─────────────────────────────────────────
  // 정상 JSON 파싱
  // ─────────────────────────────────────────
  group('정상 LLM 응답 파싱', () {
    test('단일 살림 도메인 파싱', () {
      const response = '''
{
  "captures": [
    {
      "domain": "살림",
      "summary": "스타벅스 아메리카노 6000원 지출",
      "data": {
        "direction": "지출",
        "amount": 6000,
        "category": "식비",
        "memo": "스타벅스 아메리카노"
      },
      "confidence": 0.92
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.length, 1);
      expect(results.first.domain, '살림');
      expect(results.first.summary, '스타벅스 아메리카노 6000원 지출');
      expect(results.first.confidence, closeTo(0.92, 0.001));
      expect(results.first.data['direction'], '지출');
      expect(results.first.data['amount'], 6000);
    });

    test('복수 도메인 동시 파싱', () {
      const response = '''
{
  "captures": [
    {
      "domain": "살림",
      "summary": "점심 9000원 지출",
      "data": {"direction": "지출", "amount": 9000},
      "confidence": 0.92
    },
    {
      "domain": "식사",
      "summary": "점심 김치찌개",
      "data": {"mealType": "점심", "description": "김치찌개", "amount": 9000},
      "confidence": 0.90
    },
    {
      "domain": "건강",
      "summary": "서울내과 감기 진료 15000원",
      "data": {"type": "hospital", "hospitalName": "서울내과", "amount": 15000},
      "confidence": 0.88
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.length, 3);
      expect(results[0].domain, '살림');
      expect(results[1].domain, '식사');
      expect(results[2].domain, '건강');
    });

    test('일정 도메인 파싱 - 날짜 포함', () {
      const response = '''
{
  "captures": [
    {
      "domain": "일정",
      "summary": "5월 10일 오후 3시 치과 예약",
      "data": {
        "date": "2026-05-10",
        "time": "15:00",
        "title": "치과 예약",
        "location": "강남 치과"
      },
      "confidence": 0.87
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.first.domain, '일정');
      expect(results.first.data['date'], '2026-05-10');
      expect(results.first.data['time'], '15:00');
    });

    test('할일 도메인 파싱', () {
      const response = '''
{
  "captures": [
    {
      "domain": "할일",
      "summary": "내일까지 보고서 제출",
      "data": {"title": "보고서 제출", "dueDate": "2026-05-06"},
      "confidence": 0.80
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.first.domain, '할일');
      expect(results.first.data['dueDate'], '2026-05-06');
    });

    test('메모 도메인 파싱', () {
      const response = '''
{
  "captures": [
    {
      "domain": "메모",
      "summary": "새 기능 아이디어",
      "data": {"content": "다크모드 추가 아이디어"},
      "confidence": 0.60
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.first.domain, '메모');
    });

    test('빈 captures 배열', () {
      const response = '{"captures": []}';
      final results = parseResults(response);
      expect(results.isEmpty, true);
    });
  });

  // ─────────────────────────────────────────
  // JSON 앞뒤 텍스트 처리 (LLM 응답 포맷 다양성)
  // ─────────────────────────────────────────
  group('LLM 응답 텍스트 주변 처리', () {
    test('JSON 앞에 텍스트가 있어도 파싱 성공', () {
      const response = '''네, 분석했습니다.
{
  "captures": [
    {
      "domain": "살림",
      "summary": "커피 4500원",
      "data": {"amount": 4500},
      "confidence": 0.90
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.length, 1);
      expect(results.first.domain, '살림');
    });

    test('JSON 뒤에 텍스트가 있어도 파싱 성공', () {
      const response = '''{"captures": [{"domain": "메모", "summary": "아이디어", "data": {}, "confidence": 0.65}]}
위와 같이 분석했습니다.''';

      final results = parseResults(response);
      expect(results.length, 1);
    });

    test('마크다운 코드블록 내 JSON 파싱', () {
      const response = '''```json
{
  "captures": [
    {
      "domain": "건강",
      "summary": "아스피린 복용",
      "data": {"name": "아스피린"},
      "confidence": 0.75
    }
  ]
}
```''';

      final results = parseResults(response);
      expect(results.length, 1);
      expect(results.first.domain, '건강');
    });
  });

  // ─────────────────────────────────────────
  // 결측 필드 기본값 처리
  // ─────────────────────────────────────────
  group('결측 필드 기본값 처리', () {
    test('domain 없으면 "메모"로 대체', () {
      const response = '''
{
  "captures": [
    {
      "summary": "뭔가 기록",
      "data": {},
      "confidence": 0.70
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.first.domain, '메모');
    });

    test('summary 없으면 빈 문자열', () {
      const response = '''
{
  "captures": [
    {
      "domain": "메모",
      "data": {},
      "confidence": 0.50
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.first.summary, '');
    });

    test('confidence 없으면 0.5 기본값', () {
      const response = '''
{
  "captures": [
    {
      "domain": "메모",
      "summary": "기본값 테스트",
      "data": {}
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.first.confidence, closeTo(0.5, 0.001));
    });

    test('data 없으면 빈 Map', () {
      const response = '''
{
  "captures": [
    {
      "domain": "메모",
      "summary": "데이터 없음",
      "confidence": 0.60
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.first.data.isEmpty, true);
    });
  });

  // ─────────────────────────────────────────
  // 비정상 입력 처리 (에러 폴백)
  // ─────────────────────────────────────────
  group('비정상 입력 폴백', () {
    test('순수 텍스트 응답 → 메모 폴백', () {
      const response = '오늘 커피 한 잔 마셨어요';
      final results = parseResults(response);
      expect(results.length, 1);
      expect(results.first.domain, '메모');
      expect(results.first.summary, response);
      expect(results.first.confidence, closeTo(0.5, 0.001));
      expect(results.first.data['raw'], response);
    });

    test('깨진 JSON → 메모 폴백', () {
      const response = '{"captures": [{"domain": "살림",,,,}]}';
      final results = parseResults(response);
      // 파싱 실패 시 폴백 처리
      expect(results.isNotEmpty, true);
    });

    test('빈 문자열 → 빈 리스트 또는 폴백', () {
      final results = parseResults('');
      // JSON 없으면 빈 리스트
      expect(results.isEmpty, true);
    });

    test('null 유사 입력(공백만) → 빈 리스트', () {
      final results = parseResults('   ');
      expect(results.isEmpty, true);
    });
  });

  // ─────────────────────────────────────────
  // 데이터 필드 타입 검증
  // ─────────────────────────────────────────
  group('살림 데이터 필드 타입', () {
    test('amount는 int로 파싱', () {
      const response = '''
{
  "captures": [
    {
      "domain": "살림",
      "summary": "마트 3만원",
      "data": {"direction": "지출", "amount": 30000},
      "confidence": 0.91
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.first.data['amount'], isA<int>());
      expect(results.first.data['amount'], 30000);
    });

    test('direction은 수입/지출 문자열', () {
      const response = '''
{
  "captures": [
    {
      "domain": "살림",
      "summary": "월급",
      "data": {"direction": "수입", "amount": 3000000},
      "confidence": 0.95
    }
  ]
}''';

      final results = parseResults(response);
      expect(results.first.data['direction'], '수입');
    });
  });

  // ─────────────────────────────────────────
  // confidence 범위 검증
  // ─────────────────────────────────────────
  group('confidence 값 범위', () {
    test('파싱된 confidence는 0.0 ~ 1.0 범위', () {
      const response = '''
{
  "captures": [
    {"domain": "살림", "summary": "A", "data": {}, "confidence": 0.0},
    {"domain": "식사", "summary": "B", "data": {}, "confidence": 0.5},
    {"domain": "건강", "summary": "C", "data": {}, "confidence": 1.0}
  ]
}''';

      final results = parseResults(response);
      for (final r in results) {
        expect(r.confidence, inInclusiveRange(0.0, 1.0));
      }
    });

    test('confidence 내림차순 정렬', () {
      const response = '''
{
  "captures": [
    {"domain": "메모", "summary": "C", "data": {}, "confidence": 0.60},
    {"domain": "살림", "summary": "A", "data": {}, "confidence": 0.95},
    {"domain": "식사", "summary": "B", "data": {}, "confidence": 0.80}
  ]
}''';

      final results = parseResults(response);
      final sorted = [...results]
        ..sort((a, b) => b.confidence.compareTo(a.confidence));

      expect(sorted.first.domain, '살림');
      expect(sorted.last.domain, '메모');
    });
  });
}
