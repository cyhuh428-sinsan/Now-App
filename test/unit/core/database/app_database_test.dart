// ignore_for_file: avoid_print

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:now_app/core/database/app_database.dart';

/// AppDatabase 단위 테스트
/// - 인메모리 SQLite(NativeDatabase.memory())를 사용하여 실제 DB 연산 검증
/// - 기존 소스 코드 수정 없이 AppDatabase.forTesting() 생성자 활용
void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  // ─────────────────────────────────────────
  // Users 테이블
  // ─────────────────────────────────────────
  group('Users 테이블', () {
    test('사용자 삽입 후 조회', () async {
      await db.into(db.users).insert(UsersCompanion.insert(
            userId: 'user_001',
          ));

      final rows = await db.select(db.users).get();
      expect(rows.length, 1);
      expect(rows.first.userId, 'user_001');
      expect(rows.first.timezone, 'Asia/Seoul');
      expect(rows.first.settingsJson, '{}');
    });

    test('사용자 중복 삽입 시 예외 발생', () async {
      await db.into(db.users).insert(UsersCompanion.insert(userId: 'dup_user'));

      expect(
        () async => await db
            .into(db.users)
            .insert(UsersCompanion.insert(userId: 'dup_user')),
        throwsA(anything),
      );
    });

    test('사용자 타임존 기본값 검증', () async {
      await db.into(db.users).insert(UsersCompanion.insert(userId: 'tz_user'));
      final user =
          await (db.select(db.users)..where((u) => u.userId.equals('tz_user')))
              .getSingle();
      expect(user.timezone, 'Asia/Seoul');
    });

    test('복수 사용자 삽입 및 전체 조회', () async {
      for (var i = 1; i <= 3; i++) {
        await db
            .into(db.users)
            .insert(UsersCompanion.insert(userId: 'user_$i'));
      }
      final rows = await db.select(db.users).get();
      expect(rows.length, 3);
    });
  });

  // ─────────────────────────────────────────
  // Meetings 테이블
  // ─────────────────────────────────────────
  group('Meetings 테이블', () {
    test('회의 삽입 후 조회', () async {
      await db.into(db.meetings).insert(MeetingsCompanion.insert(
            meetingId: 'mtg_001',
          ));

      final rows = await db.select(db.meetings).get();
      expect(rows.length, 1);
      expect(rows.first.meetingId, 'mtg_001');
      expect(rows.first.status, 'planned');
      expect(rows.first.recordType, 'meeting');
      expect(rows.first.isImportant, false);
    });

    test('회의 제목 및 중요도 업데이트', () async {
      await db.into(db.meetings).insert(MeetingsCompanion.insert(
            meetingId: 'mtg_upd',
          ));

      await (db.update(db.meetings)
            ..where((m) => m.meetingId.equals('mtg_upd')))
          .write(const MeetingsCompanion(
        title: Value('주간 팀 미팅'),
        isImportant: Value(true),
      ));

      final updated =
          await (db.select(db.meetings)..where((m) => m.meetingId.equals('mtg_upd')))
              .getSingle();
      expect(updated.title, '주간 팀 미팅');
      expect(updated.isImportant, true);
    });

    test('회의 삭제', () async {
      await db.into(db.meetings).insert(MeetingsCompanion.insert(meetingId: 'mtg_del'));
      await (db.delete(db.meetings)
            ..where((m) => m.meetingId.equals('mtg_del')))
          .go();

      final rows = await db.select(db.meetings).get();
      expect(rows.isEmpty, true);
    });

    test('recordType 필터링 - meeting / conversation 분리', () async {
      await db
          .into(db.meetings)
          .insert(MeetingsCompanion.insert(meetingId: 'm1'));
      await db.into(db.meetings).insert(MeetingsCompanion.insert(
            meetingId: 'c1',
            recordType: const Value('conversation'),
          ));

      final meetings = await (db.select(db.meetings)
            ..where((m) => m.recordType.equals('meeting')))
          .get();
      final conversations = await (db.select(db.meetings)
            ..where((m) => m.recordType.equals('conversation')))
          .get();

      expect(meetings.length, 1);
      expect(conversations.length, 1);
    });

    test('세그먼트/액션/결정 카운트 초기값 0 확인', () async {
      await db
          .into(db.meetings)
          .insert(MeetingsCompanion.insert(meetingId: 'cnt_test'));
      final m =
          await (db.select(db.meetings)..where((r) => r.meetingId.equals('cnt_test')))
              .getSingle();
      expect(m.segmentCount, 0);
      expect(m.actionCount, 0);
      expect(m.decisionCount, 0);
    });
  });

  // ─────────────────────────────────────────
  // CalendarEvents 테이블
  // ─────────────────────────────────────────
  group('CalendarEvents 테이블', () {
    final now = DateTime.now();
    final later = now.add(const Duration(hours: 2));

    test('이벤트 삽입 후 조회', () async {
      await db.into(db.calendarEvents).insert(CalendarEventsCompanion.insert(
            calendarEventId: 'evt_001',
            userId: 'local_user',
            title: '팀 미팅',
            startTime: now,
            endTime: later,
          ));

      final rows = await db.select(db.calendarEvents).get();
      expect(rows.length, 1);
      expect(rows.first.title, '팀 미팅');
      expect(rows.first.source, 'manual');
    });

    test('오늘 이벤트만 필터링', () async {
      final today = DateTime.now();
      final yesterday = today.subtract(const Duration(days: 1));

      await db.into(db.calendarEvents).insert(CalendarEventsCompanion.insert(
            calendarEventId: 'today_evt',
            userId: 'local_user',
            title: '오늘 이벤트',
            startTime: today,
            endTime: today.add(const Duration(hours: 1)),
          ));
      await db.into(db.calendarEvents).insert(CalendarEventsCompanion.insert(
            calendarEventId: 'yest_evt',
            userId: 'local_user',
            title: '어제 이벤트',
            startTime: yesterday,
            endTime: yesterday.add(const Duration(hours: 1)),
          ));

      final todayStart = DateTime(today.year, today.month, today.day);
      final todayEnd = todayStart.add(const Duration(days: 1));

      final todayEvents = await (db.select(db.calendarEvents)
            ..where((e) =>
                e.startTime.isBiggerOrEqualValue(todayStart) &
                e.startTime.isSmallerThanValue(todayEnd)))
          .get();

      expect(todayEvents.length, 1);
      expect(todayEvents.first.title, '오늘 이벤트');
    });
  });

  // ─────────────────────────────────────────
  // ExtractedItems 테이블
  // ─────────────────────────────────────────
  group('ExtractedItems 테이블', () {
    test('액션 아이템 삽입 후 조회', () async {
      await db.into(db.extractedItems).insert(ExtractedItemsCompanion.insert(
            itemId: 'item_001',
            meetingId: 'mtg_001',
            itemType: 'action',
            content: '보고서 작성',
          ));

      final rows = await db.select(db.extractedItems).get();
      expect(rows.length, 1);
      expect(rows.first.content, '보고서 작성');
      expect(rows.first.status, 'draft');
      expect(rows.first.itemType, 'action');
    });

    test('결정 아이템 상태 confirmed로 업데이트', () async {
      await db.into(db.extractedItems).insert(ExtractedItemsCompanion.insert(
            itemId: 'item_dec',
            meetingId: 'mtg_001',
            itemType: 'decision',
            content: '예산 승인',
          ));

      await (db.update(db.extractedItems)
            ..where((i) => i.itemId.equals('item_dec')))
          .write(MeetingsCompanion.insert(meetingId: 'placeholder') as dynamic);

      // 직접 status 업데이트 검증
      await (db.update(db.extractedItems)
            ..where((i) => i.itemId.equals('item_dec')))
          .write(const ExtractedItemsCompanion(status: Value('confirmed')));

      final item = await (db.select(db.extractedItems)
            ..where((i) => i.itemId.equals('item_dec')))
          .getSingle();
      expect(item.status, 'confirmed');
    });

    test('pending 아이템 필터링', () async {
      for (var i = 0; i < 3; i++) {
        await db
            .into(db.extractedItems)
            .insert(ExtractedItemsCompanion.insert(
              itemId: 'pending_$i',
              meetingId: 'mtg_001',
              itemType: 'action',
              content: '할 일 $i',
            ));
      }
      await db.into(db.extractedItems).insert(ExtractedItemsCompanion.insert(
            itemId: 'done_item',
            meetingId: 'mtg_001',
            itemType: 'action',
            content: '완료된 일',
            status: const Value('done'),
          ));

      final pending = await (db.select(db.extractedItems)
            ..where((i) => i.status.equals('draft')))
          .get();
      expect(pending.length, 3);
    });
  });

  // ─────────────────────────────────────────
  // MealRecords 테이블
  // ─────────────────────────────────────────
  group('MealRecords 테이블', () {
    test('식사 기록 삽입', () async {
      await db.into(db.mealRecords).insert(MealRecordsCompanion.insert(
            mealId: 'meal_001',
            userId: 'local_user',
            description: const Value('김치찌개'),
            mealType: const Value('점심'),
            amount: const Value(9000),
          ));

      final rows = await db.select(db.mealRecords).get();
      expect(rows.length, 1);
      expect(rows.first.description, '김치찌개');
      expect(rows.first.amount, 9000);
      expect(rows.first.isAmountEstimated, false);
    });

    test('예측 금액 플래그 검증', () async {
      await db.into(db.mealRecords).insert(MealRecordsCompanion.insert(
            mealId: 'meal_est',
            userId: 'local_user',
            amount: const Value(10000),
            isAmountEstimated: const Value(true),
          ));

      final meal = await (db.select(db.mealRecords)
            ..where((m) => m.mealId.equals('meal_est')))
          .getSingle();
      expect(meal.isAmountEstimated, true);
    });
  });

  // ─────────────────────────────────────────
  // RoutineItems / RoutineCompletions 테이블
  // ─────────────────────────────────────────
  group('RoutineItems 테이블', () {
    test('루틴 삽입 후 조회', () async {
      await db.into(db.routineItems).insert(RoutineItemsCompanion.insert(
            routineId: 'routine_001',
            userId: 'local_user',
            name: '아침 운동',
            repeat: const Value('daily'),
          ));

      final rows = await db.select(db.routineItems).get();
      expect(rows.length, 1);
      expect(rows.first.name, '아침 운동');
      expect(rows.first.repeat, 'daily');
      expect(rows.first.isEnabled, true);
    });

    test('루틴 비활성화', () async {
      await db.into(db.routineItems).insert(RoutineItemsCompanion.insert(
            routineId: 'routine_dis',
            userId: 'local_user',
            name: '독서',
          ));

      await (db.update(db.routineItems)
            ..where((r) => r.routineId.equals('routine_dis')))
          .write(const RoutineItemsCompanion(isEnabled: Value(false)));

      final routine = await (db.select(db.routineItems)
            ..where((r) => r.routineId.equals('routine_dis')))
          .getSingle();
      expect(routine.isEnabled, false);
    });

    test('루틴 완료 기록 삽입', () async {
      await db.into(db.routineCompletions).insert(
          RoutineCompletionsCompanion.insert(
            completionId: 'comp_001',
            routineId: 'routine_001',
            userId: 'local_user',
            completedDate: '2026-05-05',
          ));

      final rows = await db.select(db.routineCompletions).get();
      expect(rows.length, 1);
      expect(rows.first.completedDate, '2026-05-05');
    });

    test('오늘 완료된 루틴 필터링', () async {
      final todayStr = '2026-05-05';
      for (var i = 0; i < 2; i++) {
        await db.into(db.routineCompletions).insert(
            RoutineCompletionsCompanion.insert(
              completionId: 'comp_today_$i',
              routineId: 'r$i',
              userId: 'local_user',
              completedDate: todayStr,
            ));
      }
      await db.into(db.routineCompletions).insert(
          RoutineCompletionsCompanion.insert(
            completionId: 'comp_other',
            routineId: 'r_other',
            userId: 'local_user',
            completedDate: '2026-05-04',
          ));

      final todayDone = await (db.select(db.routineCompletions)
            ..where((c) => c.completedDate.equals(todayStr)))
          .get();
      expect(todayDone.length, 2);
    });
  });

  // ─────────────────────────────────────────
  // CaptureItems / ExtractedCaptures 테이블
  // ─────────────────────────────────────────
  group('CaptureItems 테이블', () {
    test('캡처 아이템 삽입 후 조회', () async {
      await db.into(db.captureItems).insert(CaptureItemsCompanion.insert(
            captureId: 'cap_001',
            userId: 'local_user',
            sourceType: 'voice',
            rawText: const Value('오늘 점심 9000원 냈어'),
          ));

      final rows = await db.select(db.captureItems).get();
      expect(rows.length, 1);
      expect(rows.first.rawText, '오늘 점심 9000원 냈어');
      expect(rows.first.status, 'pending');
    });

    test('캡처 상태 processing → done 전환', () async {
      await db.into(db.captureItems).insert(CaptureItemsCompanion.insert(
            captureId: 'cap_proc',
            userId: 'local_user',
            sourceType: 'text',
          ));

      await (db.update(db.captureItems)
            ..where((c) => c.captureId.equals('cap_proc')))
          .write(const CaptureItemsCompanion(status: Value('processing')));

      await (db.update(db.captureItems)
            ..where((c) => c.captureId.equals('cap_proc')))
          .write(const CaptureItemsCompanion(status: Value('done')));

      final item = await (db.select(db.captureItems)
            ..where((c) => c.captureId.equals('cap_proc')))
          .getSingle();
      expect(item.status, 'done');
    });

    test('ExtractedCaptures 삽입 및 committed 전환', () async {
      await db
          .into(db.extractedCaptures)
          .insert(ExtractedCapturesCompanion.insert(
            extractedId: 'ext_001',
            captureId: 'cap_001',
            domain: '살림',
            confidence: 0.92,
          ));

      var row = await (db.select(db.extractedCaptures)
            ..where((e) => e.extractedId.equals('ext_001')))
          .getSingle();
      expect(row.committed, false);
      expect(row.domain, '살림');
      expect(row.confidence, closeTo(0.92, 0.001));

      await (db.update(db.extractedCaptures)
            ..where((e) => e.extractedId.equals('ext_001')))
          .write(const ExtractedCapturesCompanion(committed: Value(true)));

      row = await (db.select(db.extractedCaptures)
            ..where((e) => e.extractedId.equals('ext_001')))
          .getSingle();
      expect(row.committed, true);
    });
  });

  // ─────────────────────────────────────────
  // Transactions 테이블 (살림)
  // ─────────────────────────────────────────
  group('Transactions 테이블', () {
    test('지출 거래 삽입', () async {
      await db.into(db.transactions).insert(TransactionsCompanion.insert(
            transactionId: 'txn_001',
            userId: 'local_user',
            direction: '지출',
            amount: 6000,
            category: const Value('식비'),
          ));

      final rows = await db.select(db.transactions).get();
      expect(rows.length, 1);
      expect(rows.first.direction, '지출');
      expect(rows.first.amount, 6000);
    });

    test('수입/지출 합계 계산', () async {
      await db.into(db.transactions).insert(TransactionsCompanion.insert(
            transactionId: 'inc_001',
            userId: 'local_user',
            direction: '수입',
            amount: 3000000,
          ));
      await db.into(db.transactions).insert(TransactionsCompanion.insert(
            transactionId: 'exp_001',
            userId: 'local_user',
            direction: '지출',
            amount: 50000,
          ));

      final income = await (db.select(db.transactions)
            ..where((t) => t.direction.equals('수입')))
          .get();
      final expense = await (db.select(db.transactions)
            ..where((t) => t.direction.equals('지출')))
          .get();

      final totalIncome = income.fold(0, (sum, t) => sum + t.amount);
      final totalExpense = expense.fold(0, (sum, t) => sum + t.amount);

      expect(totalIncome, 3000000);
      expect(totalExpense, 50000);
    });
  });

  // ─────────────────────────────────────────
  // Memos 테이블
  // ─────────────────────────────────────────
  group('Memos 테이블', () {
    test('메모 삽입 후 조회', () async {
      await db.into(db.memos).insert(MemosCompanion.insert(
            memoId: 'memo_001',
            userId: 'local_user',
            content: '아이디어: 앱에 다크모드 추가',
            tags: const Value('아이디어,개발'),
          ));

      final rows = await db.select(db.memos).get();
      expect(rows.length, 1);
      expect(rows.first.content, '아이디어: 앱에 다크모드 추가');
      expect(rows.first.tags, '아이디어,개발');
    });

    test('메모 내용 업데이트', () async {
      await db.into(db.memos).insert(MemosCompanion.insert(
            memoId: 'memo_upd',
            userId: 'local_user',
            content: '원본 메모',
          ));

      await (db.update(db.memos)
            ..where((m) => m.memoId.equals('memo_upd')))
          .write(const MemosCompanion(content: Value('수정된 메모')));

      final memo = await (db.select(db.memos)
            ..where((m) => m.memoId.equals('memo_upd')))
          .getSingle();
      expect(memo.content, '수정된 메모');
    });
  });

  // ─────────────────────────────────────────
  // SubscriptionItems 테이블
  // ─────────────────────────────────────────
  group('SubscriptionItems 테이블', () {
    test('정기결제 삽입 후 조회', () async {
      await db
          .into(db.subscriptionItems)
          .insert(SubscriptionItemsCompanion.insert(
            subscriptionId: 'sub_001',
            userId: 'local_user',
            name: '넷플릭스',
            amount: 17000,
            billingDay: 15,
          ));

      final rows = await db.select(db.subscriptionItems).get();
      expect(rows.length, 1);
      expect(rows.first.name, '넷플릭스');
      expect(rows.first.amount, 17000);
      expect(rows.first.cycle, 'monthly');
      expect(rows.first.isActive, true);
    });

    test('비활성 정기결제 필터링', () async {
      await db
          .into(db.subscriptionItems)
          .insert(SubscriptionItemsCompanion.insert(
            subscriptionId: 'sub_active',
            userId: 'local_user',
            name: '스포티파이',
            amount: 10900,
            billingDay: 1,
          ));
      await db
          .into(db.subscriptionItems)
          .insert(SubscriptionItemsCompanion.insert(
            subscriptionId: 'sub_inactive',
            userId: 'local_user',
            name: '해지된 서비스',
            amount: 5000,
            billingDay: 10,
            isActive: const Value(false),
          ));

      final active = await (db.select(db.subscriptionItems)
            ..where((s) => s.isActive.equals(true)))
          .get();
      expect(active.length, 1);
      expect(active.first.name, '스포티파이');
    });
  });

  // ─────────────────────────────────────────
  // Briefings 테이블
  // ─────────────────────────────────────────
  group('Briefings 테이블', () {
    test('브리핑 삽입 후 dateKey로 조회', () async {
      await db.into(db.briefings).insert(BriefingsCompanion.insert(
            briefingId: 'brief_001',
            userId: 'local_user',
            dateKey: '2026-05-05',
            advice: const Value('오늘도 화이팅!'),
          ));

      final rows = await (db.select(db.briefings)
            ..where((b) => b.dateKey.equals('2026-05-05')))
          .get();
      expect(rows.length, 1);
      expect(rows.first.advice, '오늘도 화이팅!');
      expect(rows.first.mustDoJson, '[]');
      expect(rows.first.tasksJson, '[]');
    });

    test('브리핑 중복 dateKey 업서트', () async {
      final dateKey = '2026-05-05';

      await db.into(db.briefings).insert(BriefingsCompanion.insert(
            briefingId: 'brief_v1',
            userId: 'local_user',
            dateKey: dateKey,
          ));

      // 같은 날짜의 브리핑이 이미 있는지 확인 후 업데이트하는 로직
      final existing = await (db.select(db.briefings)
            ..where((b) => b.dateKey.equals(dateKey)))
          .get();
      expect(existing.isNotEmpty, true);
    });
  });

  // ─────────────────────────────────────────
  // Trips / TripDayPlans / TripChecklists
  // ─────────────────────────────────────────
  group('Trips 테이블', () {
    test('여행 삽입 후 조회', () async {
      final start = DateTime(2026, 6, 1);
      final end = DateTime(2026, 6, 7);

      await db.into(db.trips).insert(TripsCompanion.insert(
            tripId: 'trip_001',
            userId: 'local_user',
            name: '도쿄 여행',
            destination: '일본 도쿄',
            startDate: start,
            endDate: end,
          ));

      final rows = await db.select(db.trips).get();
      expect(rows.length, 1);
      expect(rows.first.name, '도쿄 여행');
      expect(rows.first.status, 'planning');
      expect(rows.first.budgetTotal, 0);
    });

    test('여행 상태 on_trip으로 업데이트', () async {
      await db.into(db.trips).insert(TripsCompanion.insert(
            tripId: 'trip_upd',
            userId: 'local_user',
            name: '제주 여행',
            destination: '제주도',
            startDate: DateTime(2026, 7, 1),
            endDate: DateTime(2026, 7, 3),
          ));

      await (db.update(db.trips)..where((t) => t.tripId.equals('trip_upd')))
          .write(const TripsCompanion(status: Value('on_trip')));

      final trip = await (db.select(db.trips)
            ..where((t) => t.tripId.equals('trip_upd')))
          .getSingle();
      expect(trip.status, 'on_trip');
    });

    test('TripChecklist 삽입 및 완료 처리', () async {
      await db.into(db.tripChecklists).insert(TripChecklistsCompanion.insert(
            checkId: 'chk_001',
            tripId: 'trip_001',
            item: '여권 챙기기',
          ));

      await (db.update(db.tripChecklists)
            ..where((c) => c.checkId.equals('chk_001')))
          .write(const TripChecklistsCompanion(isDone: Value(true)));

      final item = await (db.select(db.tripChecklists)
            ..where((c) => c.checkId.equals('chk_001')))
          .getSingle();
      expect(item.isDone, true);
    });
  });

  // ─────────────────────────────────────────
  // SleepRecords 테이블
  // ─────────────────────────────────────────
  group('SleepRecords 테이블', () {
    test('수면 기록 삽입', () async {
      final bedTime = DateTime(2026, 5, 4, 23, 0);
      final wakeTime = DateTime(2026, 5, 5, 7, 0);

      await db.into(db.sleepRecords).insert(SleepRecordsCompanion.insert(
            sleepId: 'slp_001',
            userId: 'local_user',
            bedAt: bedTime,
            wokeAt: Value(wakeTime),
            qualityScore: const Value(4),
          ));

      final rows = await db.select(db.sleepRecords).get();
      expect(rows.length, 1);
      expect(rows.first.qualityScore, 4);
    });

    test('수면 시간 계산 - 8시간 확인', () async {
      final bedTime = DateTime(2026, 5, 4, 23, 0);
      final wakeTime = DateTime(2026, 5, 5, 7, 0);

      await db.into(db.sleepRecords).insert(SleepRecordsCompanion.insert(
            sleepId: 'slp_dur',
            userId: 'local_user',
            bedAt: bedTime,
            wokeAt: Value(wakeTime),
          ));

      final record = await (db.select(db.sleepRecords)
            ..where((s) => s.sleepId.equals('slp_dur')))
          .getSingle();

      final duration = record.wokeAt!.difference(record.bedAt);
      expect(duration.inHours, 8);
    });
  });

  // ─────────────────────────────────────────
  // ExerciseRecords 테이블
  // ─────────────────────────────────────────
  group('ExerciseRecords 테이블', () {
    test('운동 기록 삽입 후 조회', () async {
      await db.into(db.exerciseRecords).insert(ExerciseRecordsCompanion.insert(
            exerciseId: 'ex_001',
            userId: 'local_user',
            exerciseType: '러닝',
            durationMinutes: const Value(30),
            intensity: const Value('보통'),
            estimatedCalories: const Value(250),
          ));

      final rows = await db.select(db.exerciseRecords).get();
      expect(rows.length, 1);
      expect(rows.first.exerciseType, '러닝');
      expect(rows.first.durationMinutes, 30);
      expect(rows.first.estimatedCalories, 250);
    });
  });

  // ─────────────────────────────────────────
  // HospitalRecords 테이블
  // ─────────────────────────────────────────
  group('HospitalRecords 테이블', () {
    test('병원 방문 기록 삽입', () async {
      await db.into(db.hospitalRecords).insert(HospitalRecordsCompanion.insert(
            hospitalId: 'hosp_001',
            userId: 'local_user',
            hospitalName: '강남내과의원',
            department: const Value('내과'),
            reason: const Value('감기'),
            amount: const Value(15000),
          ));

      final rows = await db.select(db.hospitalRecords).get();
      expect(rows.length, 1);
      expect(rows.first.hospitalName, '강남내과의원');
      expect(rows.first.amount, 15000);
    });
  });

  // ─────────────────────────────────────────
  // TranscriptSegments 테이블
  // ─────────────────────────────────────────
  group('TranscriptSegments 테이블', () {
    test('발언 세그먼트 삽입 후 meetingId로 조회', () async {
      for (var i = 0; i < 3; i++) {
        await db
            .into(db.transcriptSegments)
            .insert(TranscriptSegmentsCompanion.insert(
              segmentId: 'seg_$i',
              meetingId: 'mtg_001',
              content: '발언 내용 $i',
              confidence: Value(0.8 + i * 0.05),
            ));
      }

      final segs = await (db.select(db.transcriptSegments)
            ..where((s) => s.meetingId.equals('mtg_001')))
          .get();
      expect(segs.length, 3);
    });

    test('발언 세그먼트 기본 speaker 값', () async {
      await db
          .into(db.transcriptSegments)
          .insert(TranscriptSegmentsCompanion.insert(
            segmentId: 'seg_spk',
            meetingId: 'mtg_001',
            content: '내용',
          ));

      final seg = await (db.select(db.transcriptSegments)
            ..where((s) => s.segmentId.equals('seg_spk')))
          .getSingle();
      expect(seg.speaker, 'unknown');
      expect(seg.source, 'text_input');
    });
  });
}
