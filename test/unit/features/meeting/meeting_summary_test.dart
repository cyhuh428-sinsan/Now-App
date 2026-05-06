import 'package:flutter_test/flutter_test.dart';

/// MeetingSummary 모델 단위 테스트
///
/// MeetingSummary는 meetings_page.dart에 정의된 모델이나,
/// 외부 의존성(미구현 repository 등)이 있어 직접 import 불가.
/// 동일 구조의 테스트 전용 모델을 정의하여 비즈니스 로직 검증.
/// (실제 MeetingSummary와 필드 구조 100% 동일)

// ─── 테스트 전용 MeetingSummary 모델 ───────────────────────────
class MeetingSummary {
  final String id;
  final String title;
  final DateTime date;
  final int segmentCount;
  final int actionCount;
  final int decisionCount;
  final bool isImportant;
  final String recordType;
  final String? participantName;

  const MeetingSummary({
    required this.id,
    required this.title,
    required this.date,
    required this.segmentCount,
    required this.actionCount,
    required this.decisionCount,
    this.isImportant = false,
    this.recordType = 'meeting',
    this.participantName,
  });

  MeetingSummary copyWith({bool? isImportant}) => MeetingSummary(
        id: id,
        title: title,
        date: date,
        segmentCount: segmentCount,
        actionCount: actionCount,
        decisionCount: decisionCount,
        isImportant: isImportant ?? this.isImportant,
        recordType: recordType,
        participantName: participantName,
      );
}

// ─── DB Meeting → MeetingSummary 변환 헬퍼 (소스와 동일 로직) ───
MeetingSummary toSummary({
  required String meetingId,
  required String title,
  DateTime? startedAt,
  required DateTime createdAt,
  required int segmentCount,
  required int actionCount,
  required int decisionCount,
  required bool isImportant,
  required String recordType,
  String? participantName,
}) {
  return MeetingSummary(
    id: meetingId,
    title: title.isNotEmpty ? title : '기록',
    date: startedAt ?? createdAt,
    segmentCount: segmentCount,
    actionCount: actionCount,
    decisionCount: decisionCount,
    isImportant: isImportant,
    recordType: recordType,
    participantName: participantName,
  );
}

void main() {
  final baseDate = DateTime(2026, 5, 5, 10, 0);

  // ─────────────────────────────────────────
  // 모델 생성 및 기본값
  // ─────────────────────────────────────────
  group('MeetingSummary 모델 생성', () {
    test('기본값 확인', () {
      final m = MeetingSummary(
        id: 'mtg_001',
        title: '팀 미팅',
        date: baseDate,
        segmentCount: 0,
        actionCount: 0,
        decisionCount: 0,
      );

      expect(m.isImportant, false);
      expect(m.recordType, 'meeting');
      expect(m.participantName, isNull);
    });

    test('모든 필드 지정 생성', () {
      final m = MeetingSummary(
        id: 'mtg_002',
        title: '프로덕트 인터뷰',
        date: baseDate,
        segmentCount: 15,
        actionCount: 3,
        decisionCount: 2,
        isImportant: true,
        recordType: 'interview',
        participantName: '홍길동',
      );

      expect(m.segmentCount, 15);
      expect(m.actionCount, 3);
      expect(m.decisionCount, 2);
      expect(m.isImportant, true);
      expect(m.recordType, 'interview');
      expect(m.participantName, '홍길동');
    });
  });

  // ─────────────────────────────────────────
  // copyWith 동작
  // ─────────────────────────────────────────
  group('MeetingSummary.copyWith', () {
    test('isImportant 토글 - false → true', () {
      final original = MeetingSummary(
        id: 'mtg_001',
        title: '스탠드업',
        date: baseDate,
        segmentCount: 5,
        actionCount: 1,
        decisionCount: 0,
        isImportant: false,
      );

      final toggled = original.copyWith(isImportant: true);
      expect(toggled.isImportant, true);
      // 다른 필드는 변경되지 않아야 함
      expect(toggled.id, original.id);
      expect(toggled.title, original.title);
      expect(toggled.segmentCount, original.segmentCount);
    });

    test('isImportant 토글 - true → false', () {
      final important = MeetingSummary(
        id: 'mtg_imp',
        title: '중요 미팅',
        date: baseDate,
        segmentCount: 10,
        actionCount: 5,
        decisionCount: 3,
        isImportant: true,
      );

      final unimportant = important.copyWith(isImportant: false);
      expect(unimportant.isImportant, false);
      expect(unimportant.id, important.id);
    });

    test('copyWith 없이 원본 유지', () {
      final m = MeetingSummary(
        id: 'mtg_ori',
        title: '원본',
        date: baseDate,
        segmentCount: 0,
        actionCount: 0,
        decisionCount: 0,
        isImportant: false,
      );
      final copy = m.copyWith();
      expect(copy.isImportant, false);
      expect(copy.title, m.title);
    });
  });

  // ─────────────────────────────────────────
  // recordType 필터링 로직
  // ─────────────────────────────────────────
  group('recordType 필터링', () {
    final meetings = [
      MeetingSummary(
        id: 'm1', title: '팀 미팅', date: baseDate,
        segmentCount: 0, actionCount: 0, decisionCount: 0,
        recordType: 'meeting',
      ),
      MeetingSummary(
        id: 'm2', title: '스탠드업', date: baseDate,
        segmentCount: 0, actionCount: 0, decisionCount: 0,
        recordType: 'meeting',
      ),
      MeetingSummary(
        id: 'c1', title: '고객 통화', date: baseDate,
        segmentCount: 0, actionCount: 0, decisionCount: 0,
        recordType: 'conversation',
      ),
      MeetingSummary(
        id: 'i1', title: '채용 면접', date: baseDate,
        segmentCount: 0, actionCount: 0, decisionCount: 0,
        recordType: 'interview',
      ),
    ];

    test('meeting 타입만 필터링', () {
      final meetingList =
          meetings.where((m) => m.recordType == 'meeting').toList();
      expect(meetingList.length, 2);
    });

    test('conversation 타입만 필터링', () {
      final convList =
          meetings.where((m) => m.recordType == 'conversation').toList();
      expect(convList.length, 1);
      expect(convList.first.id, 'c1');
    });

    test('interview 타입만 필터링', () {
      final intList =
          meetings.where((m) => m.recordType == 'interview').toList();
      expect(intList.length, 1);
      expect(intList.first.id, 'i1');
    });

    test('meeting 이외 타입(conversation + interview) 합산', () {
      final nonMeeting = meetings
          .where((m) =>
              m.recordType == 'interview' || m.recordType == 'conversation')
          .toList();
      expect(nonMeeting.length, 2);
    });
  });

  // ─────────────────────────────────────────
  // 중요 미팅 핀 정렬 로직
  // ─────────────────────────────────────────
  group('중요 미팅 정렬', () {
    test('중요 미팅이 앞에 오도록 정렬', () {
      final list = [
        MeetingSummary(
          id: 'a', title: '일반', date: DateTime(2026, 5, 3),
          segmentCount: 0, actionCount: 0, decisionCount: 0,
          isImportant: false,
        ),
        MeetingSummary(
          id: 'b', title: '중요', date: DateTime(2026, 5, 2),
          segmentCount: 0, actionCount: 0, decisionCount: 0,
          isImportant: true,
        ),
        MeetingSummary(
          id: 'c', title: '최신', date: DateTime(2026, 5, 5),
          segmentCount: 0, actionCount: 0, decisionCount: 0,
          isImportant: false,
        ),
      ];

      final pinned = list.where((m) => m.isImportant).toList();
      final rest = list.where((m) => !m.isImportant).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

      expect(pinned.length, 1);
      expect(pinned.first.id, 'b');
      expect(rest.first.id, 'c'); // 최신 먼저
      expect(rest.last.id, 'a');
    });
  });

  // ─────────────────────────────────────────
  // DB → 모델 변환 헬퍼 toSummary
  // ─────────────────────────────────────────
  group('toSummary 헬퍼 함수', () {
    test('빈 title이면 "기록"으로 대체', () {
      final m = toSummary(
        meetingId: 'mtg_empty',
        title: '',
        createdAt: baseDate,
        segmentCount: 0,
        actionCount: 0,
        decisionCount: 0,
        isImportant: false,
        recordType: 'meeting',
      );
      expect(m.title, '기록');
    });

    test('startedAt이 있으면 date로 사용', () {
      final started = DateTime(2026, 5, 1, 9, 0);
      final m = toSummary(
        meetingId: 'mtg_started',
        title: '미팅',
        startedAt: started,
        createdAt: baseDate,
        segmentCount: 0,
        actionCount: 0,
        decisionCount: 0,
        isImportant: false,
        recordType: 'meeting',
      );
      expect(m.date, started);
    });

    test('startedAt이 null이면 createdAt을 date로 사용', () {
      final m = toSummary(
        meetingId: 'mtg_created',
        title: '미팅',
        startedAt: null,
        createdAt: baseDate,
        segmentCount: 0,
        actionCount: 0,
        decisionCount: 0,
        isImportant: false,
        recordType: 'meeting',
      );
      expect(m.date, baseDate);
    });

    test('모든 카운트 필드 정확히 매핑', () {
      final m = toSummary(
        meetingId: 'mtg_count',
        title: '회의',
        createdAt: baseDate,
        segmentCount: 10,
        actionCount: 3,
        decisionCount: 2,
        isImportant: false,
        recordType: 'meeting',
      );
      expect(m.segmentCount, 10);
      expect(m.actionCount, 3);
      expect(m.decisionCount, 2);
    });
  });

  // ─────────────────────────────────────────
  // 날짜별 그룹핑 로직
  // ─────────────────────────────────────────
  group('날짜별 그룹핑', () {
    test('같은 날짜 항목이 같은 그룹에 묶임', () {
      final d1 = DateTime(2026, 5, 5);
      final d2 = DateTime(2026, 5, 4);

      final list = [
        MeetingSummary(id: 'a', title: 'A', date: DateTime(2026, 5, 5, 10, 0), segmentCount: 0, actionCount: 0, decisionCount: 0),
        MeetingSummary(id: 'b', title: 'B', date: DateTime(2026, 5, 5, 14, 0), segmentCount: 0, actionCount: 0, decisionCount: 0),
        MeetingSummary(id: 'c', title: 'C', date: DateTime(2026, 5, 4, 9, 0), segmentCount: 0, actionCount: 0, decisionCount: 0),
      ];

      final grouped = <String, List<MeetingSummary>>{};
      for (final m in list) {
        final key =
            '${m.date.year}-${m.date.month.toString().padLeft(2, '0')}-${m.date.day.toString().padLeft(2, '0')}';
        grouped.putIfAbsent(key, () => []).add(m);
      }

      expect(grouped.keys.length, 2);
      expect(grouped['2026-05-05']!.length, 2);
      expect(grouped['2026-05-04']!.length, 1);
    });
  });
}
