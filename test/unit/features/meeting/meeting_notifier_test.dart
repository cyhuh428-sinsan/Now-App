import 'package:flutter_test/flutter_test.dart';

/// MeetingSummariesNotifier 단위 테스트
///
/// meetings_page.dart의 MeetingSummariesNotifier StateNotifier 로직 검증.
/// LocalMeetingRepository가 미구현이므로 인메모리 Mock 구현 사용.
/// 기존 소스 코드를 수정하지 않고 테스트 전용 클래스로 동일 로직 검증.

// ─── 테스트 전용 MeetingSummary (meetings_page.dart와 동일 구조) ─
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

  MeetingSummary copyWith({bool? isImportant, String? title}) => MeetingSummary(
        id: id,
        title: title ?? this.title,
        date: date,
        segmentCount: segmentCount,
        actionCount: actionCount,
        decisionCount: decisionCount,
        isImportant: isImportant ?? this.isImportant,
        recordType: recordType,
        participantName: participantName,
      );
}

// ─── Mock Repository 인터페이스 ───────────────────────────────────
abstract class IMeetingRepository {
  Future<List<MeetingSummary>> getAllMeetings();
  Future<void> toggleImportant(String id, bool value);
  Future<void> deleteMeeting(String id);
  Future<void> updateTitle(String id, String title);
}

// ─── 인메모리 Mock Repository ────────────────────────────────────
class MockMeetingRepository implements IMeetingRepository {
  final List<MeetingSummary> _store;
  final List<String> calledMethods = [];

  MockMeetingRepository(List<MeetingSummary> initial)
      : _store = List.from(initial);

  @override
  Future<List<MeetingSummary>> getAllMeetings() async {
    calledMethods.add('getAllMeetings');
    return List.from(_store);
  }

  @override
  Future<void> toggleImportant(String id, bool value) async {
    calledMethods.add('toggleImportant:$id:$value');
    final idx = _store.indexWhere((m) => m.id == id);
    if (idx >= 0) {
      _store[idx] = _store[idx].copyWith(isImportant: value);
    }
  }

  @override
  Future<void> deleteMeeting(String id) async {
    calledMethods.add('deleteMeeting:$id');
    _store.removeWhere((m) => m.id == id);
  }

  @override
  Future<void> updateTitle(String id, String title) async {
    calledMethods.add('updateTitle:$id:$title');
    final idx = _store.indexWhere((m) => m.id == id);
    if (idx >= 0) {
      _store[idx] = _store[idx].copyWith(title: title);
    }
  }
}

// ─── MeetingSummariesNotifier 동일 로직 ──────────────────────────
class MeetingSummariesNotifier {
  List<MeetingSummary> state;
  final IMeetingRepository _repo;

  MeetingSummariesNotifier(this._repo) : state = [] {
    _load();
  }

  Future<void> _load() async {
    final rows = await _repo.getAllMeetings();
    state = rows;
  }

  Future<void> addMeeting(MeetingSummary summary) async {
    state = [summary, ...state];
  }

  Future<void> toggleImportant(String id) async {
    final target = state.firstWhere((m) => m.id == id);
    await _repo.toggleImportant(id, !target.isImportant);
    state = state
        .map((m) => m.id == id ? m.copyWith(isImportant: !m.isImportant) : m)
        .toList();
  }

  Future<void> deleteMeeting(String id) async {
    await _repo.deleteMeeting(id);
    state = state.where((m) => m.id != id).toList();
  }

  Future<void> updateTitle(String id, String title) async {
    await _repo.updateTitle(id, title);
    state = state
        .map((m) => m.id == id ? m.copyWith(title: title) : m)
        .toList();
  }
}

// ─── 테스트 픽스처 ───────────────────────────────────────────────
final baseDate = DateTime(2026, 5, 5, 10, 0);

MeetingSummary makeMeeting({
  required String id,
  String title = '테스트 미팅',
  bool isImportant = false,
  String recordType = 'meeting',
}) =>
    MeetingSummary(
      id: id,
      title: title,
      date: baseDate,
      segmentCount: 0,
      actionCount: 0,
      decisionCount: 0,
      isImportant: isImportant,
      recordType: recordType,
    );

void main() {
  // ─────────────────────────────────────────
  // 초기 로드
  // ─────────────────────────────────────────
  group('MeetingSummariesNotifier 초기 로드', () {
    test('빈 저장소면 state가 빈 리스트', () async {
      final repo = MockMeetingRepository([]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {}); // _load 완료 대기
      expect(notifier.state.isEmpty, true);
    });

    test('저장소에 미팅이 있으면 state에 로드됨', () async {
      final repo = MockMeetingRepository([
        makeMeeting(id: 'mtg_001'),
        makeMeeting(id: 'mtg_002'),
      ]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});
      expect(notifier.state.length, 2);
    });

    test('_load 시 getAllMeetings 호출됨', () async {
      final repo = MockMeetingRepository([]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});
      expect(repo.calledMethods.contains('getAllMeetings'), true);
    });
  });

  // ─────────────────────────────────────────
  // addMeeting
  // ─────────────────────────────────────────
  group('addMeeting', () {
    test('새 미팅이 state 맨 앞에 추가됨', () async {
      final repo = MockMeetingRepository([makeMeeting(id: 'existing')]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.addMeeting(makeMeeting(id: 'new_mtg', title: '새 미팅'));
      expect(notifier.state.first.id, 'new_mtg');
    });

    test('addMeeting 후 state 길이 증가', () async {
      final repo = MockMeetingRepository([]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      expect(notifier.state.length, 0);
      await notifier.addMeeting(makeMeeting(id: 'new1'));
      expect(notifier.state.length, 1);
      await notifier.addMeeting(makeMeeting(id: 'new2'));
      expect(notifier.state.length, 2);
    });

    test('여러 번 addMeeting 시 최신이 항상 맨 앞', () async {
      final repo = MockMeetingRepository([]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.addMeeting(makeMeeting(id: 'first'));
      await notifier.addMeeting(makeMeeting(id: 'second'));
      await notifier.addMeeting(makeMeeting(id: 'third'));

      expect(notifier.state.first.id, 'third');
      expect(notifier.state.last.id, 'first');
    });
  });

  // ─────────────────────────────────────────
  // toggleImportant
  // ─────────────────────────────────────────
  group('toggleImportant', () {
    test('false → true 토글', () async {
      final repo = MockMeetingRepository([makeMeeting(id: 'mtg_001', isImportant: false)]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.toggleImportant('mtg_001');
      expect(notifier.state.first.isImportant, true);
    });

    test('true → false 토글', () async {
      final repo = MockMeetingRepository([makeMeeting(id: 'mtg_001', isImportant: true)]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.toggleImportant('mtg_001');
      expect(notifier.state.first.isImportant, false);
    });

    test('토글 시 repo.toggleImportant 호출됨', () async {
      final repo = MockMeetingRepository([makeMeeting(id: 'mtg_001', isImportant: false)]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.toggleImportant('mtg_001');
      expect(repo.calledMethods.any((m) => m.startsWith('toggleImportant:mtg_001')), true);
    });

    test('다른 미팅의 isImportant에 영향 없음', () async {
      final repo = MockMeetingRepository([
        makeMeeting(id: 'm1', isImportant: false),
        makeMeeting(id: 'm2', isImportant: false),
      ]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.toggleImportant('m1');
      final m2 = notifier.state.firstWhere((m) => m.id == 'm2');
      expect(m2.isImportant, false); // m2는 영향받지 않음
    });

    test('두 번 토글하면 원래 값으로 복귀', () async {
      final repo = MockMeetingRepository([makeMeeting(id: 'mtg_001', isImportant: false)]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.toggleImportant('mtg_001');
      await notifier.toggleImportant('mtg_001');
      expect(notifier.state.first.isImportant, false);
    });
  });

  // ─────────────────────────────────────────
  // deleteMeeting
  // ─────────────────────────────────────────
  group('deleteMeeting', () {
    test('미팅 삭제 후 state에서 제거됨', () async {
      final repo = MockMeetingRepository([
        makeMeeting(id: 'del_001'),
        makeMeeting(id: 'keep_001'),
      ]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.deleteMeeting('del_001');
      expect(notifier.state.any((m) => m.id == 'del_001'), false);
      expect(notifier.state.any((m) => m.id == 'keep_001'), true);
    });

    test('삭제 후 state 길이 감소', () async {
      final repo = MockMeetingRepository([
        makeMeeting(id: 'm1'),
        makeMeeting(id: 'm2'),
        makeMeeting(id: 'm3'),
      ]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.deleteMeeting('m2');
      expect(notifier.state.length, 2);
    });

    test('삭제 시 repo.deleteMeeting 호출됨', () async {
      final repo = MockMeetingRepository([makeMeeting(id: 'target')]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.deleteMeeting('target');
      expect(repo.calledMethods.contains('deleteMeeting:target'), true);
    });

    test('존재하지 않는 ID 삭제 시 state 변화 없음', () async {
      final repo = MockMeetingRepository([makeMeeting(id: 'm1')]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.deleteMeeting('nonexistent');
      expect(notifier.state.length, 1);
    });

    test('전체 삭제 후 빈 state', () async {
      final repo = MockMeetingRepository([
        makeMeeting(id: 'm1'),
        makeMeeting(id: 'm2'),
      ]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.deleteMeeting('m1');
      await notifier.deleteMeeting('m2');
      expect(notifier.state.isEmpty, true);
    });
  });

  // ─────────────────────────────────────────
  // updateTitle
  // ─────────────────────────────────────────
  group('updateTitle', () {
    test('제목 업데이트 성공', () async {
      final repo = MockMeetingRepository([makeMeeting(id: 'mtg_001', title: '원본 제목')]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.updateTitle('mtg_001', '수정된 제목');
      expect(notifier.state.first.title, '수정된 제목');
    });

    test('제목 업데이트 시 다른 필드 유지', () async {
      final repo = MockMeetingRepository([
        makeMeeting(id: 'mtg_001', title: '원본', isImportant: true),
      ]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.updateTitle('mtg_001', '새 제목');
      final updated = notifier.state.first;
      expect(updated.title, '새 제목');
      expect(updated.isImportant, true); // 다른 필드 유지
    });

    test('제목 업데이트 시 repo.updateTitle 호출됨', () async {
      final repo = MockMeetingRepository([makeMeeting(id: 'mtg_001')]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.updateTitle('mtg_001', '새 제목');
      expect(
        repo.calledMethods.any((m) => m.startsWith('updateTitle:mtg_001')),
        true,
      );
    });

    test('여러 미팅 중 특정 미팅 제목만 변경', () async {
      final repo = MockMeetingRepository([
        makeMeeting(id: 'm1', title: '미팅 A'),
        makeMeeting(id: 'm2', title: '미팅 B'),
      ]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      await notifier.updateTitle('m1', '수정된 미팅 A');
      final m1 = notifier.state.firstWhere((m) => m.id == 'm1');
      final m2 = notifier.state.firstWhere((m) => m.id == 'm2');
      expect(m1.title, '수정된 미팅 A');
      expect(m2.title, '미팅 B'); // 변경 없음
    });
  });

  // ─────────────────────────────────────────
  // 복합 시나리오
  // ─────────────────────────────────────────
  group('복합 시나리오', () {
    test('추가 → 핀 → 제목 수정 → 삭제 플로우', () async {
      final repo = MockMeetingRepository([]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      // 1. 미팅 추가
      await notifier.addMeeting(makeMeeting(id: 'flow_mtg', title: '초안'));
      expect(notifier.state.length, 1);

      // 2. 중요 핀
      await notifier.toggleImportant('flow_mtg');
      expect(notifier.state.first.isImportant, true);

      // 3. 제목 수정
      await notifier.updateTitle('flow_mtg', '완성된 미팅');
      expect(notifier.state.first.title, '완성된 미팅');

      // 4. 삭제
      await notifier.deleteMeeting('flow_mtg');
      expect(notifier.state.isEmpty, true);
    });

    test('대량 미팅 추가 후 필터링', () async {
      final repo = MockMeetingRepository([]);
      final notifier = MeetingSummariesNotifier(repo);
      await Future.microtask(() {});

      // 10개 추가 (5개 meeting, 5개 conversation)
      for (var i = 0; i < 5; i++) {
        await notifier.addMeeting(makeMeeting(id: 'mtg_$i', recordType: 'meeting'));
        await notifier.addMeeting(makeMeeting(id: 'conv_$i', recordType: 'conversation'));
      }

      final meetings = notifier.state.where((m) => m.recordType == 'meeting').toList();
      final convs = notifier.state.where((m) => m.recordType == 'conversation').toList();

      expect(meetings.length, 5);
      expect(convs.length, 5);
    });
  });
}
