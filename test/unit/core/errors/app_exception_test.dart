import 'package:flutter_test/flutter_test.dart';
import 'package:now_app/core/errors/app_exception.dart';

/// AppException (Freezed Union) 단위 테스트
/// - 각 예외 타입의 생성 및 패턴 매칭 검증
/// - Freezed union의 when/map 분기 동작 검증
void main() {
  group('AppException - NetworkException', () {
    test('NetworkException 생성 및 메시지 확인', () {
      const ex = AppException.network('인터넷 연결이 없습니다');
      expect(ex, isA<NetworkException>());
      final ne = ex as NetworkException;
      expect(ne.message, '인터넷 연결이 없습니다');
    });

    test('NetworkException when 분기 - network 케이스 호출', () {
      const ex = AppException.network('타임아웃');
      final result = ex.when(
        network: (msg) => 'network:$msg',
        server: (_, __, ___) => 'server',
        conflict: (_) => 'conflict',
        notYetAvailable: (_) => 'notYet',
        unknown: (_) => 'unknown',
      );
      expect(result, 'network:타임아웃');
    });

    test('NetworkException maybeWhen - 기본값 반환', () {
      const ex = AppException.network('오류');
      final result = ex.maybeWhen(
        server: (_, __, ___) => 'server',
        orElse: () => 'other',
      );
      expect(result, 'other');
    });
  });

  group('AppException - ServerException', () {
    test('ServerException 생성 및 필드 확인', () {
      const ex = AppException.server(500, 'INTERNAL_ERROR', '서버 오류');
      expect(ex, isA<ServerException>());
      final se = ex as ServerException;
      expect(se.statusCode, 500);
      expect(se.code, 'INTERNAL_ERROR');
      expect(se.message, '서버 오류');
    });

    test('ServerException 404 케이스', () {
      const ex = AppException.server(404, 'NOT_FOUND', '리소스를 찾을 수 없습니다');
      final se = ex as ServerException;
      expect(se.statusCode, 404);
      expect(se.code, 'NOT_FOUND');
    });

    test('ServerException when 분기 - statusCode 반환', () {
      const ex = AppException.server(503, 'SERVICE_UNAVAILABLE', '서비스 중단');
      final code = ex.when(
        network: (_) => 0,
        server: (status, _, __) => status,
        conflict: (_) => -1,
        notYetAvailable: (_) => -2,
        unknown: (_) => -3,
      );
      expect(code, 503);
    });
  });

  group('AppException - ConflictException', () {
    test('ConflictException 생성 및 code 확인', () {
      const ex = AppException.conflict('DUPLICATE_ENTRY');
      expect(ex, isA<ConflictException>());
      final ce = ex as ConflictException;
      expect(ce.code, 'DUPLICATE_ENTRY');
    });

    test('ConflictException when 분기', () {
      const ex = AppException.conflict('DUPLICATE_USER');
      final result = ex.when(
        network: (_) => 'network',
        server: (_, __, ___) => 'server',
        conflict: (code) => 'conflict:$code',
        notYetAvailable: (_) => 'notYet',
        unknown: (_) => 'unknown',
      );
      expect(result, 'conflict:DUPLICATE_USER');
    });
  });

  group('AppException - NotYetAvailableException', () {
    test('NotYetAvailableException 생성', () {
      const ex = AppException.notYetAvailable('AI 분석');
      expect(ex, isA<NotYetAvailableException>());
      final nya = ex as NotYetAvailableException;
      expect(nya.feature, 'AI 분석');
    });

    test('NotYetAvailableException when 분기', () {
      const ex = AppException.notYetAvailable('여행 플래너');
      final result = ex.when(
        network: (_) => '',
        server: (_, __, ___) => '',
        conflict: (_) => '',
        notYetAvailable: (feat) => '미지원:$feat',
        unknown: (_) => '',
      );
      expect(result, '미지원:여행 플래너');
    });
  });

  group('AppException - UnknownException', () {
    test('UnknownException 생성', () {
      const ex = AppException.unknown('알 수 없는 오류');
      expect(ex, isA<UnknownException>());
      final ue = ex as UnknownException;
      expect(ue.message, '알 수 없는 오류');
    });

    test('UnknownException when 분기', () {
      const ex = AppException.unknown('예외 발생');
      final result = ex.when(
        network: (_) => false,
        server: (_, __, ___) => false,
        conflict: (_) => false,
        notYetAvailable: (_) => false,
        unknown: (_) => true,
      );
      expect(result, true);
    });
  });

  group('AppException - 타입 구별', () {
    test('서로 다른 예외 타입은 동등하지 않음', () {
      const network = AppException.network('오류');
      const unknown = AppException.unknown('오류');
      // 같은 메시지라도 타입이 다르면 다른 인스턴스
      expect(network, isNot(unknown));
    });

    test('동일 타입·동일 값은 동등', () {
      const ex1 = AppException.network('연결 오류');
      const ex2 = AppException.network('연결 오류');
      expect(ex1, equals(ex2));
    });

    test('동일 타입·다른 값은 비동등', () {
      const ex1 = AppException.network('오류 A');
      const ex2 = AppException.network('오류 B');
      expect(ex1, isNot(ex2));
    });

    test('map으로 예외 타입별 사용자 메시지 생성', () {
      final exceptions = <AppException>[
        const AppException.network('네트워크'),
        const AppException.server(500, 'ERR', '서버'),
        const AppException.conflict('CONFLICT'),
        const AppException.notYetAvailable('기능'),
        const AppException.unknown('알 수 없음'),
      ];

      final labels = exceptions.map((e) => e.when(
            network: (_) => 'network',
            server: (_, __, ___) => 'server',
            conflict: (_) => 'conflict',
            notYetAvailable: (_) => 'notYetAvailable',
            unknown: (_) => 'unknown',
          ));

      expect(labels.toList(), [
        'network',
        'server',
        'conflict',
        'notYetAvailable',
        'unknown',
      ]);
    });
  });
}
