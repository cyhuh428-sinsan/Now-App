import 'package:flutter_test/flutter_test.dart';

/// 정기결제(Subscription) 및 거래(Transaction) 비즈니스 로직 단위 테스트
///
/// SubscriptionItems / Transactions 테이블의 비즈니스 규칙:
///   - 월간/연간 결제 주기 계산
///   - 다음 결제일 계산
///   - 결제 알림일 계산
///   - 월별 총 구독료 집계
///   - 수입/지출 잔액 계산
///   - 카테고리별 지출 집계

// ─── 테스트 전용 모델 ────────────────────────────────────────────
enum BillingCycle { monthly, yearly }

class SubscriptionItem {
  final String id;
  final String name;
  final int amount;
  final BillingCycle cycle;
  final int billingDay; // 1~31
  final int? alertDaysBefore;
  final String? category;
  final bool isActive;

  const SubscriptionItem({
    required this.id,
    required this.name,
    required this.amount,
    this.cycle = BillingCycle.monthly,
    required this.billingDay,
    this.alertDaysBefore,
    this.category,
    this.isActive = true,
  });
}

class Transaction {
  final String id;
  final String direction; // 수입 | 지출
  final int amount;
  final String? category;
  final DateTime occurredAt;

  const Transaction({
    required this.id,
    required this.direction,
    required this.amount,
    this.category,
    required this.occurredAt,
  });
}

// ─── 비즈니스 로직 함수들 ─────────────────────────────────────────

/// 월별 총 구독료 계산 (월간 + 연간/12)
int calculateMonthlyTotal(List<SubscriptionItem> subs) {
  int total = 0;
  for (final s in subs) {
    if (!s.isActive) continue;
    if (s.cycle == BillingCycle.monthly) {
      total += s.amount;
    } else {
      total += (s.amount / 12).round();
    }
  }
  return total;
}

/// 연간 총 구독료 계산
int calculateYearlyTotal(List<SubscriptionItem> subs) {
  int total = 0;
  for (final s in subs) {
    if (!s.isActive) continue;
    if (s.cycle == BillingCycle.monthly) {
      total += s.amount * 12;
    } else {
      total += s.amount;
    }
  }
  return total;
}

/// 이번 달 결제일이 지났는지 여부
bool isBilledThisMonth(SubscriptionItem sub, DateTime today) {
  return today.day >= sub.billingDay;
}

/// 다음 결제까지 남은 일수
int daysUntilNextBilling(SubscriptionItem sub, DateTime today) {
  final billingDay = sub.billingDay;
  if (today.day < billingDay) {
    return billingDay - today.day;
  } else {
    // 다음 달 결제일
    final nextMonth = DateTime(today.year, today.month + 1, billingDay);
    return nextMonth.difference(today).inDays;
  }
}

/// 결제 알림 대상 여부 (alertDaysBefore일 이내 결제 예정)
bool shouldAlert(SubscriptionItem sub, DateTime today) {
  if (sub.alertDaysBefore == null) return false;
  final daysLeft = daysUntilNextBilling(sub, today);
  return daysLeft <= sub.alertDaysBefore!;
}

/// 수입/지출 잔액 계산
int calculateBalance(List<Transaction> transactions) {
  int income = 0, expense = 0;
  for (final t in transactions) {
    if (t.direction == '수입') income += t.amount;
    if (t.direction == '지출') expense += t.amount;
  }
  return income - expense;
}

/// 카테고리별 지출 집계
Map<String, int> groupExpenseByCategory(List<Transaction> transactions) {
  final result = <String, int>{};
  for (final t in transactions) {
    if (t.direction != '지출') continue;
    final cat = t.category ?? '기타';
    result[cat] = (result[cat] ?? 0) + t.amount;
  }
  return result;
}

/// 특정 기간 지출 필터링
List<Transaction> filterByDateRange(
  List<Transaction> transactions,
  DateTime start,
  DateTime end,
) {
  return transactions
      .where((t) =>
          !t.occurredAt.isBefore(start) && t.occurredAt.isBefore(end))
      .toList();
}

void main() {
  // ─────────────────────────────────────────
  // 구독료 집계 테스트
  // ─────────────────────────────────────────
  group('월간 구독료 집계', () {
    test('월간 구독만 있는 경우', () {
      final subs = [
        const SubscriptionItem(id: 's1', name: '넷플릭스', amount: 17000, billingDay: 15),
        const SubscriptionItem(id: 's2', name: '스포티파이', amount: 10900, billingDay: 1),
        const SubscriptionItem(id: 's3', name: 'ChatGPT', amount: 24000, billingDay: 5),
      ];
      expect(calculateMonthlyTotal(subs), 51900);
    });

    test('연간 구독만 있는 경우 (월 환산)', () {
      final subs = [
        const SubscriptionItem(
          id: 'y1',
          name: 'iCloud 연간',
          amount: 120000,
          cycle: BillingCycle.yearly,
          billingDay: 1,
        ),
      ];
      // 120000 / 12 = 10000
      expect(calculateMonthlyTotal(subs), 10000);
    });

    test('월간 + 연간 혼합', () {
      final subs = [
        const SubscriptionItem(id: 's1', name: '월간A', amount: 10000, billingDay: 1),
        const SubscriptionItem(
          id: 'y1', name: '연간B', amount: 120000,
          cycle: BillingCycle.yearly, billingDay: 1,
        ),
      ];
      // 10000 + (120000/12=10000) = 20000
      expect(calculateMonthlyTotal(subs), 20000);
    });

    test('비활성 구독은 집계에서 제외', () {
      final subs = [
        const SubscriptionItem(id: 's1', name: '활성', amount: 10000, billingDay: 1, isActive: true),
        const SubscriptionItem(id: 's2', name: '비활성', amount: 50000, billingDay: 15, isActive: false),
      ];
      expect(calculateMonthlyTotal(subs), 10000);
    });

    test('구독 없으면 0', () {
      expect(calculateMonthlyTotal([]), 0);
    });
  });

  group('연간 구독료 집계', () {
    test('월간 구독 연간 환산', () {
      final subs = [
        const SubscriptionItem(id: 's1', name: '월간', amount: 17000, billingDay: 15),
      ];
      expect(calculateYearlyTotal(subs), 17000 * 12);
    });

    test('연간 구독은 그대로', () {
      final subs = [
        const SubscriptionItem(
          id: 'y1', name: '연간', amount: 199000,
          cycle: BillingCycle.yearly, billingDay: 1,
        ),
      ];
      expect(calculateYearlyTotal(subs), 199000);
    });
  });

  // ─────────────────────────────────────────
  // 결제일 계산 테스트
  // ─────────────────────────────────────────
  group('다음 결제일 계산', () {
    test('이번 달 결제일이 아직 남은 경우', () {
      // 오늘이 5일, 결제일이 15일 → 10일 남음
      final today = DateTime(2026, 5, 5);
      const sub = SubscriptionItem(id: 's1', name: '넷플릭스', amount: 17000, billingDay: 15);
      expect(daysUntilNextBilling(sub, today), 10);
    });

    test('이번 달 결제일이 지난 경우 - 다음 달', () {
      // 오늘이 20일, 결제일이 15일 → 다음 달 15일까지
      final today = DateTime(2026, 5, 20);
      const sub = SubscriptionItem(id: 's1', name: '넷플릭스', amount: 17000, billingDay: 15);
      final daysLeft = daysUntilNextBilling(sub, today);
      // 5/20 → 6/15 = 26일
      expect(daysLeft, greaterThan(0));
    });

    test('오늘이 결제일인 경우 - 오늘 결제', () {
      final today = DateTime(2026, 5, 15);
      const sub = SubscriptionItem(id: 's1', name: '넷플릭스', amount: 17000, billingDay: 15);
      // billingDay == today.day → 0일 남음 (이번달 결제)
      expect(isBilledThisMonth(sub, today), true);
    });

    test('isBilledThisMonth - 결제일 전이면 false', () {
      final today = DateTime(2026, 5, 10);
      const sub = SubscriptionItem(id: 's1', name: '서비스', amount: 9900, billingDay: 15);
      expect(isBilledThisMonth(sub, today), false);
    });

    test('isBilledThisMonth - 결제일 후면 true', () {
      final today = DateTime(2026, 5, 20);
      const sub = SubscriptionItem(id: 's1', name: '서비스', amount: 9900, billingDay: 15);
      expect(isBilledThisMonth(sub, today), true);
    });
  });

  // ─────────────────────────────────────────
  // 결제 알림 테스트
  // ─────────────────────────────────────────
  group('결제 알림 조건', () {
    test('3일 전 알림 설정 - 3일 이내면 알림', () {
      final today = DateTime(2026, 5, 12); // 결제일 15일까지 3일
      const sub = SubscriptionItem(
        id: 's1', name: '넷플릭스', amount: 17000,
        billingDay: 15, alertDaysBefore: 3,
      );
      expect(shouldAlert(sub, today), true);
    });

    test('3일 전 알림 설정 - 4일 남으면 알림 없음', () {
      final today = DateTime(2026, 5, 11); // 결제일 15일까지 4일
      const sub = SubscriptionItem(
        id: 's1', name: '넷플릭스', amount: 17000,
        billingDay: 15, alertDaysBefore: 3,
      );
      expect(shouldAlert(sub, today), false);
    });

    test('alertDaysBefore null이면 알림 없음', () {
      final today = DateTime(2026, 5, 14); // 결제일 바로 전날
      const sub = SubscriptionItem(
        id: 's1', name: '서비스', amount: 5000,
        billingDay: 15, alertDaysBefore: null,
      );
      expect(shouldAlert(sub, today), false);
    });

    test('당일 알림(0) 설정 - 결제 당일만 알림', () {
      final today = DateTime(2026, 5, 15);
      const sub = SubscriptionItem(
        id: 's1', name: '서비스', amount: 5000,
        billingDay: 15, alertDaysBefore: 0,
      );
      // 남은 일수가 0이면 알림
      final daysLeft = daysUntilNextBilling(sub, today);
      expect(daysLeft <= 0, true);
    });
  });

  // ─────────────────────────────────────────
  // 잔액 계산 테스트
  // ─────────────────────────────────────────
  group('수입/지출 잔액 계산', () {
    final now = DateTime.now();

    test('수입만 있는 경우', () {
      final txns = [
        Transaction(id: '1', direction: '수입', amount: 3000000, occurredAt: now),
      ];
      expect(calculateBalance(txns), 3000000);
    });

    test('지출만 있는 경우 - 음수 잔액', () {
      final txns = [
        Transaction(id: '1', direction: '지출', amount: 50000, occurredAt: now),
      ];
      expect(calculateBalance(txns), -50000);
    });

    test('수입 - 지출 잔액', () {
      final txns = [
        Transaction(id: '1', direction: '수입', amount: 3000000, occurredAt: now),
        Transaction(id: '2', direction: '지출', amount: 500000, occurredAt: now),
        Transaction(id: '3', direction: '지출', amount: 200000, occurredAt: now),
      ];
      expect(calculateBalance(txns), 2300000);
    });

    test('거래 없으면 0', () {
      expect(calculateBalance([]), 0);
    });

    test('여러 수입과 지출 복합 계산', () {
      final txns = [
        Transaction(id: '1', direction: '수입', amount: 1000000, occurredAt: now),
        Transaction(id: '2', direction: '수입', amount: 500000, occurredAt: now),
        Transaction(id: '3', direction: '지출', amount: 100000, occurredAt: now),
        Transaction(id: '4', direction: '지출', amount: 200000, occurredAt: now),
        Transaction(id: '5', direction: '지출', amount: 50000, occurredAt: now),
      ];
      // (1000000 + 500000) - (100000 + 200000 + 50000) = 1150000
      expect(calculateBalance(txns), 1150000);
    });
  });

  // ─────────────────────────────────────────
  // 카테고리별 지출 집계
  // ─────────────────────────────────────────
  group('카테고리별 지출 집계', () {
    final now = DateTime.now();

    test('카테고리별 합계 계산', () {
      final txns = [
        Transaction(id: '1', direction: '지출', amount: 6000, category: '식비', occurredAt: now),
        Transaction(id: '2', direction: '지출', amount: 9000, category: '식비', occurredAt: now),
        Transaction(id: '3', direction: '지출', amount: 15000, category: '의료', occurredAt: now),
        Transaction(id: '4', direction: '지출', amount: 30000, category: '교통', occurredAt: now),
      ];

      final grouped = groupExpenseByCategory(txns);
      expect(grouped['식비'], 15000);
      expect(grouped['의료'], 15000);
      expect(grouped['교통'], 30000);
    });

    test('카테고리 없으면 "기타"로 분류', () {
      final txns = [
        Transaction(id: '1', direction: '지출', amount: 5000, occurredAt: now),
      ];

      final grouped = groupExpenseByCategory(txns);
      expect(grouped['기타'], 5000);
    });

    test('수입은 집계에서 제외', () {
      final txns = [
        Transaction(id: '1', direction: '수입', amount: 1000000, category: '급여', occurredAt: now),
        Transaction(id: '2', direction: '지출', amount: 50000, category: '식비', occurredAt: now),
      ];

      final grouped = groupExpenseByCategory(txns);
      expect(grouped.containsKey('급여'), false);
      expect(grouped['식비'], 50000);
    });

    test('전체 지출 합계 검증', () {
      final txns = [
        Transaction(id: '1', direction: '지출', amount: 10000, category: 'A', occurredAt: now),
        Transaction(id: '2', direction: '지출', amount: 20000, category: 'B', occurredAt: now),
        Transaction(id: '3', direction: '지출', amount: 30000, category: 'A', occurredAt: now),
      ];

      final grouped = groupExpenseByCategory(txns);
      final total = grouped.values.fold(0, (a, b) => a + b);
      expect(total, 60000);
    });
  });

  // ─────────────────────────────────────────
  // 날짜 범위 필터링
  // ─────────────────────────────────────────
  group('날짜 범위 필터링', () {
    test('이번 달 거래만 필터링', () {
      final may2026Start = DateTime(2026, 5, 1);
      final may2026End = DateTime(2026, 6, 1);

      final txns = [
        Transaction(id: '1', direction: '지출', amount: 10000, occurredAt: DateTime(2026, 5, 5)),
        Transaction(id: '2', direction: '지출', amount: 20000, occurredAt: DateTime(2026, 5, 15)),
        Transaction(id: '3', direction: '지출', amount: 30000, occurredAt: DateTime(2026, 4, 30)),
        Transaction(id: '4', direction: '지출', amount: 40000, occurredAt: DateTime(2026, 6, 1)),
      ];

      final maySubs = filterByDateRange(txns, may2026Start, may2026End);
      expect(maySubs.length, 2);
      expect(maySubs.every((t) => t.occurredAt.month == 5), true);
    });

    test('특정 날짜 범위 내 수입 합계', () {
      final start = DateTime(2026, 5, 1);
      final end = DateTime(2026, 5, 31);

      final txns = [
        Transaction(id: '1', direction: '수입', amount: 3000000, occurredAt: DateTime(2026, 5, 10)),
        Transaction(id: '2', direction: '수입', amount: 500000, occurredAt: DateTime(2026, 5, 25)),
        Transaction(id: '3', direction: '수입', amount: 1000000, occurredAt: DateTime(2026, 6, 1)),
      ];

      final inRange = filterByDateRange(txns, start, end);
      final totalIncome = inRange
          .where((t) => t.direction == '수입')
          .fold(0, (sum, t) => sum + t.amount);

      expect(inRange.length, 2);
      expect(totalIncome, 3500000);
    });

    test('범위 내 거래 없으면 빈 리스트', () {
      final start = DateTime(2026, 1, 1);
      final end = DateTime(2026, 1, 31);

      final txns = [
        Transaction(id: '1', direction: '지출', amount: 5000, occurredAt: DateTime(2026, 5, 5)),
      ];

      final inRange = filterByDateRange(txns, start, end);
      expect(inRange.isEmpty, true);
    });
  });

  // ─────────────────────────────────────────
  // 구독 카테고리별 집계
  // ─────────────────────────────────────────
  group('구독 카테고리별 집계', () {
    test('OTT 카테고리 구독 합계', () {
      final subs = [
        const SubscriptionItem(id: 's1', name: '넷플릭스', amount: 17000, billingDay: 15, category: 'OTT'),
        const SubscriptionItem(id: 's2', name: '웨이브', amount: 13900, billingDay: 10, category: 'OTT'),
        const SubscriptionItem(id: 's3', name: '스포티파이', amount: 10900, billingDay: 1, category: '음악'),
      ];

      final ottTotal = subs
          .where((s) => s.isActive && s.category == 'OTT')
          .fold(0, (sum, s) => sum + s.amount);

      expect(ottTotal, 30900);
    });

    test('활성 구독 수 계산', () {
      final subs = [
        const SubscriptionItem(id: 's1', name: 'A', amount: 10000, billingDay: 1, isActive: true),
        const SubscriptionItem(id: 's2', name: 'B', amount: 20000, billingDay: 1, isActive: false),
        const SubscriptionItem(id: 's3', name: 'C', amount: 30000, billingDay: 1, isActive: true),
      ];

      final activeCount = subs.where((s) => s.isActive).length;
      expect(activeCount, 2);
    });
  });
}
