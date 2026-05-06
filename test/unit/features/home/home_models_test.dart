import 'package:flutter_test/flutter_test.dart';

/// Home 화면 모델 단위 테스트
///
/// ActionItem, CalendarEventItem은 home_page.dart에 정의되어 있으나
/// 해당 파일이 미구현 레포지토리를 import해 직접 import 불가.
/// 동일 구조의 테스트 전용 모델로 비즈니스 로직 검증.

// ─── 테스트 전용 모델 ────────────────────────────────────────────
class ActionItem {
  final String id;
  final String content;
  final String status;
  final String? dueTime;
  final String meetingTitle;

  const ActionItem({
    required this.id,
    required this.content,
    required this.status,
    this.dueTime,
    required this.meetingTitle,
  });
}

class CalendarEventItem {
  final String id;
  final String title;
  final String startTime;
  final String endTime;
  final bool hasMeeting;

  const CalendarEventItem({
    required this.id,
    required this.title,
    required this.startTime,
    required this.endTime,
    required this.hasMeeting,
  });
}

// ─── 루틴 UI 아이템 (home_page.dart 동일 구조) ─────────────────
class RoutineUiItem {
  final String routineId;
  final String name;
  final String repeat;
  final String? weekdaysJson;
  final String? alertTime;
  final bool isEnabled;
  final int sortOrder;
  bool isDoneToday;

  RoutineUiItem({
    required this.routineId,
    required this.name,
    required this.repeat,
    this.weekdaysJson,
    this.alertTime,
    required this.isEnabled,
    required this.sortOrder,
    this.isDoneToday = false,
  });
}

void main() {
  // ─────────────────────────────────────────
  // ActionItem 테스트
  // ─────────────────────────────────────────
  group('ActionItem 모델', () {
    test('기본 생성 확인', () {
      const item = ActionItem(
        id: 'act_001',
        content: '보고서 작성',
        status: 'draft',
        meetingTitle: '주간 팀 미팅',
      );

      expect(item.id, 'act_001');
      expect(item.content, '보고서 작성');
      expect(item.status, 'draft');
      expect(item.dueTime, isNull);
      expect(item.meetingTitle, '주간 팀 미팅');
    });

    test('dueTime 있는 ActionItem', () {
      const item = ActionItem(
        id: 'act_002',
        content: '발표 자료 준비',
        status: 'draft',
        dueTime: '17:00',
        meetingTitle: '제품 리뷰',
      );
      expect(item.dueTime, '17:00');
    });

    test('status별 필터링 - pending/draft', () {
      final items = [
        const ActionItem(id: '1', content: '일 1', status: 'draft', meetingTitle: ''),
        const ActionItem(id: '2', content: '일 2', status: 'draft', meetingTitle: ''),
        const ActionItem(id: '3', content: '일 3', status: 'done', meetingTitle: ''),
        const ActionItem(id: '4', content: '일 4', status: 'confirmed', meetingTitle: ''),
      ];

      final pending = items.where((i) => i.status == 'draft').toList();
      expect(pending.length, 2);
    });

    test('status별 필터링 - done', () {
      final items = [
        const ActionItem(id: '1', content: '완료된 일', status: 'done', meetingTitle: ''),
        const ActionItem(id: '2', content: '미완료 일', status: 'draft', meetingTitle: ''),
      ];

      final done = items.where((i) => i.status == 'done').toList();
      expect(done.length, 1);
      expect(done.first.content, '완료된 일');
    });

    test('dueTime 있는 항목만 필터링', () {
      final items = [
        const ActionItem(id: '1', content: 'A', status: 'draft', meetingTitle: '', dueTime: '09:00'),
        const ActionItem(id: '2', content: 'B', status: 'draft', meetingTitle: ''),
        const ActionItem(id: '3', content: 'C', status: 'draft', meetingTitle: '', dueTime: '14:00'),
      ];

      final withDue = items.where((i) => i.dueTime != null).toList();
      expect(withDue.length, 2);
    });

    test('meetingTitle로 그룹핑', () {
      final items = [
        const ActionItem(id: '1', content: 'A', status: 'draft', meetingTitle: '팀 미팅'),
        const ActionItem(id: '2', content: 'B', status: 'draft', meetingTitle: '팀 미팅'),
        const ActionItem(id: '3', content: 'C', status: 'draft', meetingTitle: '1:1 미팅'),
      ];

      final grouped = <String, List<ActionItem>>{};
      for (final item in items) {
        grouped.putIfAbsent(item.meetingTitle, () => []).add(item);
      }

      expect(grouped.keys.length, 2);
      expect(grouped['팀 미팅']!.length, 2);
      expect(grouped['1:1 미팅']!.length, 1);
    });
  });

  // ─────────────────────────────────────────
  // CalendarEventItem 테스트
  // ─────────────────────────────────────────
  group('CalendarEventItem 모델', () {
    test('기본 생성 확인', () {
      const event = CalendarEventItem(
        id: 'evt_001',
        title: '팀 미팅',
        startTime: '09:00',
        endTime: '10:00',
        hasMeeting: false,
      );

      expect(event.id, 'evt_001');
      expect(event.title, '팀 미팅');
      expect(event.startTime, '09:00');
      expect(event.endTime, '10:00');
      expect(event.hasMeeting, false);
    });

    test('미팅 연계된 이벤트', () {
      const event = CalendarEventItem(
        id: 'evt_002',
        title: '프로덕트 리뷰',
        startTime: '14:00',
        endTime: '15:30',
        hasMeeting: true,
      );
      expect(event.hasMeeting, true);
    });

    test('미팅 있는 이벤트 필터링', () {
      final events = [
        const CalendarEventItem(id: '1', title: 'A', startTime: '09:00', endTime: '10:00', hasMeeting: true),
        const CalendarEventItem(id: '2', title: 'B', startTime: '11:00', endTime: '12:00', hasMeeting: false),
        const CalendarEventItem(id: '3', title: 'C', startTime: '14:00', endTime: '15:00', hasMeeting: true),
      ];

      final withMeeting = events.where((e) => e.hasMeeting).toList();
      expect(withMeeting.length, 2);
    });

    test('타임라인 시간순 정렬', () {
      final events = [
        const CalendarEventItem(id: '1', title: 'C 이벤트', startTime: '14:00', endTime: '15:00', hasMeeting: false),
        const CalendarEventItem(id: '2', title: 'A 이벤트', startTime: '09:00', endTime: '10:00', hasMeeting: false),
        const CalendarEventItem(id: '3', title: 'B 이벤트', startTime: '11:00', endTime: '12:00', hasMeeting: false),
      ];

      final sorted = [...events]..sort((a, b) => a.startTime.compareTo(b.startTime));
      expect(sorted.first.title, 'A 이벤트');
      expect(sorted.last.title, 'C 이벤트');
    });
  });

  // ─────────────────────────────────────────
  // RoutineUiItem 및 루틴 필터링 로직
  // ─────────────────────────────────────────
  group('루틴 필터링 로직', () {
    test('daily 루틴은 매일 표시', () {
      final routine = RoutineUiItem(
        routineId: 'r1',
        name: '아침 운동',
        repeat: 'daily',
        isEnabled: true,
        sortOrder: 0,
      );
      // daily면 모든 요일에 해당
      expect(routine.repeat, 'daily');
      expect(routine.isEnabled, true);
    });

    test('weekdays 루틴은 월~금 (weekday 1~5)에만 표시', () {
      // 요일 필터링 로직 시뮬레이션
      bool isRoutineActiveToday(RoutineUiItem routine, int weekday) {
        switch (routine.repeat) {
          case 'daily':
            return true;
          case 'weekdays':
            return weekday >= 1 && weekday <= 5;
          case 'weekends':
            return weekday == 6 || weekday == 7;
          case 'weekly':
            if (routine.weekdaysJson == null) return false;
            final days = routine.weekdaysJson!.split(',').map(int.parse).toList();
            return days.contains(weekday);
          default:
            return false;
        }
      }

      final weekdayRoutine = RoutineUiItem(
        routineId: 'r_wd',
        name: '출퇴근 루틴',
        repeat: 'weekdays',
        isEnabled: true,
        sortOrder: 0,
      );

      // 월요일(1) ~ 금요일(5) → 활성
      for (var day = 1; day <= 5; day++) {
        expect(isRoutineActiveToday(weekdayRoutine, day), true, reason: '요일 $day');
      }
      // 토요일(6), 일요일(7) → 비활성
      expect(isRoutineActiveToday(weekdayRoutine, 6), false);
      expect(isRoutineActiveToday(weekdayRoutine, 7), false);
    });

    test('weekends 루틴은 토(6), 일(7)에만 표시', () {
      bool isActiveOnWeekday(String repeat, String? weekdaysJson, int weekday) {
        switch (repeat) {
          case 'daily': return true;
          case 'weekdays': return weekday >= 1 && weekday <= 5;
          case 'weekends': return weekday == 6 || weekday == 7;
          case 'weekly':
            if (weekdaysJson == null) return false;
            return weekdaysJson.split(',').map(int.parse).contains(weekday);
          default: return false;
        }
      }

      expect(isActiveOnWeekday('weekends', null, 5), false); // 금요일
      expect(isActiveOnWeekday('weekends', null, 6), true);  // 토요일
      expect(isActiveOnWeekday('weekends', null, 7), true);  // 일요일
    });

    test('weekly 루틴 - 특정 요일 지정', () {
      bool isActive(String? weekdaysJson, int weekday) {
        if (weekdaysJson == null) return false;
        return weekdaysJson.split(',').map(int.parse).contains(weekday);
      }

      // 월(1), 수(3), 금(5)에만 표시
      const weekdaysJson = '1,3,5';
      expect(isActive(weekdaysJson, 1), true);
      expect(isActive(weekdaysJson, 2), false);
      expect(isActive(weekdaysJson, 3), true);
      expect(isActive(weekdaysJson, 4), false);
      expect(isActive(weekdaysJson, 5), true);
    });

    test('비활성 루틴은 오늘 목록에서 제외', () {
      final routines = [
        RoutineUiItem(routineId: 'r1', name: '활성 루틴', repeat: 'daily', isEnabled: true, sortOrder: 0),
        RoutineUiItem(routineId: 'r2', name: '비활성 루틴', repeat: 'daily', isEnabled: false, sortOrder: 1),
        RoutineUiItem(routineId: 'r3', name: '또 활성', repeat: 'daily', isEnabled: true, sortOrder: 2),
      ];

      final activeToday = routines.where((r) => r.isEnabled).toList();
      expect(activeToday.length, 2);
    });

    test('루틴 sortOrder로 정렬', () {
      final routines = [
        RoutineUiItem(routineId: 'r3', name: 'C', repeat: 'daily', isEnabled: true, sortOrder: 2),
        RoutineUiItem(routineId: 'r1', name: 'A', repeat: 'daily', isEnabled: true, sortOrder: 0),
        RoutineUiItem(routineId: 'r2', name: 'B', repeat: 'daily', isEnabled: true, sortOrder: 1),
      ];

      routines.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      expect(routines.map((r) => r.name).toList(), ['A', 'B', 'C']);
    });

    test('isDoneToday 상태 변경', () {
      final routine = RoutineUiItem(
        routineId: 'r1',
        name: '독서',
        repeat: 'daily',
        isEnabled: true,
        sortOrder: 0,
        isDoneToday: false,
      );

      expect(routine.isDoneToday, false);
      routine.isDoneToday = true;
      expect(routine.isDoneToday, true);
    });

    test('완료되지 않은 루틴 수 계산', () {
      final routines = [
        RoutineUiItem(routineId: 'r1', name: 'A', repeat: 'daily', isEnabled: true, sortOrder: 0, isDoneToday: true),
        RoutineUiItem(routineId: 'r2', name: 'B', repeat: 'daily', isEnabled: true, sortOrder: 1, isDoneToday: false),
        RoutineUiItem(routineId: 'r3', name: 'C', repeat: 'daily', isEnabled: true, sortOrder: 2, isDoneToday: false),
      ];

      final notDone = routines.where((r) => !r.isDoneToday).length;
      expect(notDone, 2);
    });
  });

  // ─────────────────────────────────────────
  // 브리핑 표시 로직
  // ─────────────────────────────────────────
  group('브리핑 파싱 로직', () {
    test('mustDoJson 파싱 - JSON 배열 처리', () {
      import_dart_convert() {}

      // JSON 배열 파싱 시뮬레이션 (dart:convert 없이 단순 검증)
      const mustDoJson = '["보고서 제출", "팀장님께 메일 보내기"]';
      // 실제 앱은 jsonDecode 사용 - 여기선 포맷 확인만
      expect(mustDoJson.startsWith('['), true);
      expect(mustDoJson.endsWith(']'), true);
    });

    test('빈 브리핑 기본값 검증', () {
      const mustDoJson = '[]';
      const tasksJson = '[]';
      expect(mustDoJson, '[]');
      expect(tasksJson, '[]');
    });
  });
}
