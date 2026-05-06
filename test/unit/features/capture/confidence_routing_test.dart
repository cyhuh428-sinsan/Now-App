import 'package:flutter_test/flutter_test.dart';

/// Capture 화면 Confidence 라우팅 로직 단위 테스트
///
/// capture_page.dart의 핵심 비즈니스 규칙:
///   confidence >= 0.85 → 자동 저장 (autoSaved = true)
///   0.60 <= confidence < 0.85 → 사용자 확인 요청
///   confidence < 0.60 → 검토 필요 표시 (낮은 신뢰도)
///
/// 해당 로직을 순수 Dart 함수로 추출하여 독립 검증.

// ─── 테스트 전용 추출 결과 모델 ─────────────────────────────────
enum SaveAction { autoSave, reviewNeeded, flagLow }

class ExtractedResult {
  final String domain;
  final String summary;
  final double confidence;
  final Map<String, dynamic> dataJson;
  final bool autoSaved;

  const ExtractedResult({
    required this.domain,
    required this.summary,
    required this.confidence,
    required this.dataJson,
    this.autoSaved = false,
  });

  ExtractedResult copyWith({bool? autoSaved}) => ExtractedResult(
        domain: domain,
        summary: summary,
        confidence: confidence,
        dataJson: dataJson,
        autoSaved: autoSaved ?? this.autoSaved,
      );
}

// ─── 소스와 동일한 confidence 라우팅 함수 ────────────────────────
SaveAction classifyConfidence(double confidence) {
  if (confidence >= 0.85) return SaveAction.autoSave;
  if (confidence >= 0.60) return SaveAction.reviewNeeded;
  return SaveAction.flagLow;
}

/// 배치 처리: 결과 목록에서 자동저장 대상과 검토 대상을 분리
({List<ExtractedResult> autoSaved, List<ExtractedResult> toReview})
    processResults(List<ExtractedResult> results) {
  final autoSaved = <ExtractedResult>[];
  final toReview = <ExtractedResult>[];

  for (final r in results) {
    if (r.confidence >= 0.85) {
      autoSaved.add(r.copyWith(autoSaved: true));
    } else {
      toReview.add(r);
    }
  }
  return (autoSaved: autoSaved, toReview: toReview);
}

void main() {
  // ─────────────────────────────────────────
  // classifyConfidence 단일 결과 분류
  // ─────────────────────────────────────────
  group('confidence 임계값 분류', () {
    group('자동 저장 구간 (>= 0.85)', () {
      test('0.85 정확히 → autoSave', () {
        expect(classifyConfidence(0.85), SaveAction.autoSave);
      });

      test('0.90 → autoSave', () {
        expect(classifyConfidence(0.90), SaveAction.autoSave);
      });

      test('0.92 → autoSave', () {
        expect(classifyConfidence(0.92), SaveAction.autoSave);
      });

      test('1.00 → autoSave', () {
        expect(classifyConfidence(1.00), SaveAction.autoSave);
      });

      test('0.86 → autoSave', () {
        expect(classifyConfidence(0.86), SaveAction.autoSave);
      });
    });

    group('확인 요청 구간 (0.60 ~ 0.85)', () {
      test('0.84 → reviewNeeded', () {
        expect(classifyConfidence(0.84), SaveAction.reviewNeeded);
      });

      test('0.75 → reviewNeeded', () {
        expect(classifyConfidence(0.75), SaveAction.reviewNeeded);
      });

      test('0.60 정확히 → reviewNeeded', () {
        expect(classifyConfidence(0.60), SaveAction.reviewNeeded);
      });

      test('0.65 → reviewNeeded', () {
        expect(classifyConfidence(0.65), SaveAction.reviewNeeded);
      });
    });

    group('검토 필요 구간 (< 0.60)', () {
      test('0.59 → flagLow', () {
        expect(classifyConfidence(0.59), SaveAction.flagLow);
      });

      test('0.50 → flagLow', () {
        expect(classifyConfidence(0.50), SaveAction.flagLow);
      });

      test('0.00 → flagLow', () {
        expect(classifyConfidence(0.00), SaveAction.flagLow);
      });

      test('0.30 → flagLow', () {
        expect(classifyConfidence(0.30), SaveAction.flagLow);
      });
    });

    group('경계값(boundary) 정밀 테스트', () {
      test('0.849999 → reviewNeeded (0.85 미만)', () {
        expect(classifyConfidence(0.849999), SaveAction.reviewNeeded);
      });

      test('0.850001 → autoSave (0.85 이상)', () {
        expect(classifyConfidence(0.850001), SaveAction.autoSave);
      });

      test('0.599999 → flagLow (0.60 미만)', () {
        expect(classifyConfidence(0.599999), SaveAction.flagLow);
      });

      test('0.600001 → reviewNeeded (0.60 이상)', () {
        expect(classifyConfidence(0.600001), SaveAction.reviewNeeded);
      });
    });
  });

  // ─────────────────────────────────────────
  // processResults 배치 처리
  // ─────────────────────────────────────────
  group('processResults 배치 처리', () {
    test('모두 자동저장 - confidence 모두 >= 0.85', () {
      final results = [
        const ExtractedResult(domain: '살림', summary: '스타벅스 6000원', confidence: 0.92, dataJson: {}),
        const ExtractedResult(domain: '식사', summary: '점심 김치찌개', confidence: 0.88, dataJson: {}),
      ];

      final processed = processResults(results);
      expect(processed.autoSaved.length, 2);
      expect(processed.toReview.isEmpty, true);
      expect(processed.autoSaved.every((r) => r.autoSaved), true);
    });

    test('모두 검토 필요 - confidence 모두 < 0.85', () {
      final results = [
        const ExtractedResult(domain: '할일', summary: '뭔가 해야 할 것 같음', confidence: 0.72, dataJson: {}),
        const ExtractedResult(domain: '메모', summary: '아이디어', confidence: 0.45, dataJson: {}),
      ];

      final processed = processResults(results);
      expect(processed.autoSaved.isEmpty, true);
      expect(processed.toReview.length, 2);
    });

    test('혼합 - 일부 자동저장, 일부 검토', () {
      final results = [
        const ExtractedResult(domain: '살림', summary: '지출 6000', confidence: 0.92, dataJson: {}),
        const ExtractedResult(domain: '일정', summary: '미팅 3시', confidence: 0.70, dataJson: {}),
        const ExtractedResult(domain: '메모', summary: '아이디어', confidence: 0.50, dataJson: {}),
      ];

      final processed = processResults(results);
      expect(processed.autoSaved.length, 1);
      expect(processed.toReview.length, 2);
      expect(processed.autoSaved.first.domain, '살림');
    });

    test('자동저장된 항목의 autoSaved 플래그 true', () {
      final results = [
        const ExtractedResult(domain: '건강', summary: '약 복용', confidence: 0.95, dataJson: {}),
      ];

      final processed = processResults(results);
      expect(processed.autoSaved.first.autoSaved, true);
    });

    test('검토 항목의 autoSaved 플래그 false 유지', () {
      final results = [
        const ExtractedResult(domain: '할일', summary: '뭔가', confidence: 0.65, dataJson: {}),
      ];

      final processed = processResults(results);
      expect(processed.toReview.first.autoSaved, false);
    });

    test('빈 리스트 처리', () {
      final processed = processResults([]);
      expect(processed.autoSaved.isEmpty, true);
      expect(processed.toReview.isEmpty, true);
    });

    test('단일 아이템 자동저장', () {
      final results = [
        const ExtractedResult(domain: '식사', summary: '아침 토스트', confidence: 0.88, dataJson: {}),
      ];
      final processed = processResults(results);
      expect(processed.autoSaved.length, 1);
      expect(processed.toReview.isEmpty, true);
    });

    test('자동저장 카운트 정확성', () {
      final results = List.generate(5, (i) => ExtractedResult(
            domain: '살림',
            summary: '지출 $i',
            confidence: i < 3 ? 0.90 : 0.70, // 3개 자동저장, 2개 검토
            dataJson: {},
          ));

      final processed = processResults(results);
      expect(processed.autoSaved.length, 3);
      expect(processed.toReview.length, 2);
    });
  });

  // ─────────────────────────────────────────
  // 도메인 분류 검증
  // ─────────────────────────────────────────
  group('도메인 분류', () {
    const validDomains = ['살림', '식사', '건강', '일정', '할일', '메모'];

    test('유효한 도메인 목록 확인', () {
      expect(validDomains.length, 6);
      expect(validDomains.contains('살림'), true);
      expect(validDomains.contains('식사'), true);
      expect(validDomains.contains('건강'), true);
      expect(validDomains.contains('일정'), true);
      expect(validDomains.contains('할일'), true);
      expect(validDomains.contains('메모'), true);
    });

    test('알 수 없는 도메인이면 "메모"로 폴백', () {
      String normalizeDomain(String? domain) {
        const valid = ['살림', '식사', '건강', '일정', '할일', '메모'];
        if (domain == null || !valid.contains(domain)) return '메모';
        return domain;
      }

      expect(normalizeDomain(null), '메모');
      expect(normalizeDomain('unknown'), '메모');
      expect(normalizeDomain(''), '메모');
      expect(normalizeDomain('살림'), '살림');
    });

    test('각 도메인별 결과 개수 집계', () {
      final results = [
        const ExtractedResult(domain: '살림', summary: '', confidence: 0.9, dataJson: {}),
        const ExtractedResult(domain: '살림', summary: '', confidence: 0.8, dataJson: {}),
        const ExtractedResult(domain: '식사', summary: '', confidence: 0.9, dataJson: {}),
        const ExtractedResult(domain: '메모', summary: '', confidence: 0.5, dataJson: {}),
      ];

      final countByDomain = <String, int>{};
      for (final r in results) {
        countByDomain[r.domain] = (countByDomain[r.domain] ?? 0) + 1;
      }

      expect(countByDomain['살림'], 2);
      expect(countByDomain['식사'], 1);
      expect(countByDomain['메모'], 1);
    });
  });

  // ─────────────────────────────────────────
  // autoSaved 플래그 불변성
  // ─────────────────────────────────────────
  group('ExtractedResult copyWith', () {
    test('copyWith autoSaved=true', () {
      const r = ExtractedResult(
        domain: '살림',
        summary: '6000원 지출',
        confidence: 0.92,
        dataJson: {},
        autoSaved: false,
      );
      final saved = r.copyWith(autoSaved: true);
      expect(saved.autoSaved, true);
      expect(saved.domain, r.domain);
      expect(saved.confidence, r.confidence);
    });

    test('원본은 변경되지 않음 (불변성)', () {
      const r = ExtractedResult(
        domain: '메모',
        summary: '아이디어',
        confidence: 0.70,
        dataJson: {},
        autoSaved: false,
      );
      r.copyWith(autoSaved: true);
      expect(r.autoSaved, false); // 원본 유지
    });
  });
}
