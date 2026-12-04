import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:announcer_app/account/account_config.dart';
import 'package:announcer_app/account/account_controller.dart';
import 'package:announcer_app/account/audio_backup.dart';
import 'package:announcer_app/account/cognito.dart';
import 'package:announcer_app/account/s3_backup_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const config = AccountConfig(
  kakaoNativeAppKey: 'kakao-key',
  naverClientId: 'naver-id',
  naverClientSecret: 'naver-secret',
  naverClientName: 'My Diction',
  googleServerClientId: 'google-id',
  cognitoIdentityPoolId: 'ap-northeast-2:pool',
  cognitoRegion: 'ap-northeast-2',
  s3Bucket: 'diction-backup',
  naverAuthFunctionUrl: 'https://naver.example/fn',
);

final creds = AwsCredentials(
  accessKeyId: 'AKIA_TEST',
  secretKey: 'secret',
  sessionToken: 'session-token',
  expiration: DateTime.now().add(const Duration(hours: 1)),
);

S3Client s3(http.Client client) => S3Client(
  client,
  config,
  identityId: 'ap-northeast-2:who',
  credentials: () async => creds,
);

http.Response credentialsResponse() => http.Response(
  jsonEncode({
    'IdentityId': 'ap-northeast-2:who',
    'Credentials': {
      'AccessKeyId': 'AKIA_TEST',
      'SecretKey': 'secret',
      'SessionToken': 'session-token',
      'Expiration': 1893456000,
    },
  }),
  200,
);

void main() {
  group('설정 값', () {
    test('키가 비면 그 로그인은 준비 중', () {
      const empty = AccountConfig();
      expect(empty.cloudReady, isFalse);
      expect(empty.isReady(AuthProvider.kakao), isFalse);
      expect(config.isReady(AuthProvider.kakao), isTrue);
    });
    test('클라우드 값이 없으면 키가 있어도 준비 중', () {
      const noCloud = AccountConfig(
        kakaoNativeAppKey: 'k',
        googleServerClientId: 'g',
      );
      expect(noCloud.isReady(AuthProvider.kakao), isFalse);
      expect(noCloud.isReady(AuthProvider.google), isFalse);
    });
    test('네이버는 함수 주소까지 있어야 준비', () {
      const noFn = AccountConfig(
        naverClientId: 'n',
        naverClientSecret: 's',
        cognitoIdentityPoolId: 'p',
        cognitoRegion: 'ap-northeast-2',
        s3Bucket: 'b',
      );
      expect(noFn.isReady(AuthProvider.naver), isFalse);
    });
  });

  group('Cognito', () {
    test('GetId → GetCredentialsForIdentity 순서로 부르고 로그인 토큰을 넣는다', () async {
      final targets = <String>[];
      final bodies = <Map<String, dynamic>>[];
      final client = MockClient((req) async {
        expect(
          req.url.toString(),
          'https://cognito-identity.ap-northeast-2.amazonaws.com/',
        );
        expect(
          req.headers['Content-Type'],
          startsWith('application/x-amz-json-1.1'),
        );
        targets.add(req.headers['X-Amz-Target']!);
        bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
        return targets.length == 1
            ? http.Response(
                jsonEncode({'IdentityId': 'ap-northeast-2:who'}),
                200,
              )
            : credentialsResponse();
      });
      final cognito = CognitoClient(client, config);
      const login = OidcLogin(issuer: 'kauth.kakao.com', idToken: 'tok');
      final id = await cognito.identityIdFor(login);
      final c = await cognito.credentialsFor(id, login);
      expect(targets, [
        'AWSCognitoIdentityService.GetId',
        'AWSCognitoIdentityService.GetCredentialsForIdentity',
      ]);
      expect(bodies[0]['IdentityPoolId'], 'ap-northeast-2:pool');
      expect(bodies[0]['Logins'], {'kauth.kakao.com': 'tok'});
      expect(bodies[1]['IdentityId'], 'ap-northeast-2:who');
      expect(c.accessKeyId, 'AKIA_TEST');
      expect(c.sessionToken, 'session-token');
      expect(
        c.expiration,
        DateTime.fromMillisecondsSinceEpoch(1893456000 * 1000),
      );
    });

    test(
      '네이버(DeveloperLogin)는 GetId 없이 cognito-identity.amazonaws.com 키로 열쇠를 받는다',
      () async {
        final targets = <String>[];
        Map<String, dynamic>? body;
        final client = MockClient((req) async {
          targets.add(req.headers['X-Amz-Target']!);
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return credentialsResponse();
        });
        final cognito = CognitoClient(client, config);
        const login = DeveloperLogin(
          identityId: 'ap-northeast-2:naver-who',
          token: 'dev-token',
        );
        expect(await cognito.identityIdFor(login), 'ap-northeast-2:naver-who');
        await cognito.credentialsFor('ap-northeast-2:naver-who', login);
        expect(targets, [
          'AWSCognitoIdentityService.GetCredentialsForIdentity',
        ]);
        expect(body!['Logins'], {
          'cognito-identity.amazonaws.com': 'dev-token',
        });
      },
    );

    test('Cognito가 거절하면 BackupException', () async {
      final client = MockClient(
        (_) async => http.Response('{"__type":"NotAuthorizedException"}', 400),
      );
      expect(
        () => CognitoClient(client, config).identityIdFor(
          const OidcLogin(issuer: 'accounts.google.com', idToken: 'x'),
        ),
        throwsA(isA<BackupException>()),
      );
    });

    test('네이버 함수: 액세스 토큰을 보내고 (identityId, token)을 받는다', () async {
      final client = MockClient((req) async {
        expect(req.url.toString(), 'https://naver.example/fn');
        expect(jsonDecode(req.body), {'accessToken': 'naver-access'});
        return http.Response(
          jsonEncode({'identityId': 'ap-northeast-2:n', 'token': 'dev'}),
          200,
        );
      });
      final login = await NaverAuthFunction(
        client,
        config,
      ).exchange('naver-access');
      expect(login.identityId, 'ap-northeast-2:n');
      expect(login.token, 'dev');
    });
  });

  group('S3 백업 저장소', () {
    S3BackupStore store(MockClient client) => S3BackupStore(s3(client));

    test(
      '요청은 private/<identityId>/backup.json.gz로 가고 서명·세션 토큰 헤더가 있다',
      () async {
        late http.Request seen;
        final client = MockClient((req) async {
          seen = req;
          return http.Response('', 200);
        });
        await store(client).write(Uint8List.fromList([1, 2, 3]));
        expect(seen.method, 'PUT');
        expect(seen.url.host, 'diction-backup.s3.ap-northeast-2.amazonaws.com');
        expect(
          Uri.decodeComponent(seen.url.path),
          '/private/ap-northeast-2:who/backup.json.gz',
        );
        expect(
          seen.headers['authorization'] ?? seen.headers['Authorization'],
          startsWith('AWS4-HMAC-SHA256'),
        );
        expect(
          seen.headers['x-amz-security-token'] ??
              seen.headers['X-Amz-Security-Token'],
          'session-token',
        );
        expect(seen.bodyBytes, [1, 2, 3]);
      },
    );

    test('read: 404면 null, 200이면 본문', () async {
      expect(
        await store(MockClient((_) async => http.Response('', 404))).read(),
        isNull,
      );
      final got = await store(
        MockClient((_) async => http.Response.bytes([9, 8], 200)),
      ).read();
      expect(got, [9, 8]);
    });

    test('S3 오류(500)면 BackupException', () async {
      final s = store(MockClient((_) async => http.Response('boom', 500)));
      expect(() => s.write(Uint8List(1)), throwsA(isA<BackupException>()));
      expect(() => s.read(), throwsA(isA<BackupException>()));
    });

    test('delete는 DELETE 요청 (없으면 그대로 성공)', () async {
      late String method;
      await store(
        MockClient((req) async {
          method = req.method;
          return http.Response('', 204);
        }),
      ).delete();
      expect(method, 'DELETE');
    });

    test('네트워크가 끊기면 BackupException', () async {
      final s = store(
        MockClient((_) async => throw http.ClientException('offline')),
      );
      expect(() => s.read(), throwsA(isA<BackupException>()));
    });
  });

  group('S3 녹음 파일 저장소', () {
    test('put은 private/<identityId>/audio/<uid>.wav로 audio/wav를 올린다', () async {
      late http.Request seen;
      await S3AudioStore(
        s3(
          MockClient((req) async {
            seen = req;
            return http.Response('', 200);
          }),
        ),
      ).put('abc', Uint8List.fromList([1, 2]));
      expect(seen.method, 'PUT');
      expect(
        Uri.decodeComponent(seen.url.path),
        '/private/ap-northeast-2:who/audio/abc.wav',
      );
      expect(
        seen.headers['content-type'] ?? seen.headers['Content-Type'],
        startsWith('audio/wav'),
      );
      expect(seen.bodyBytes, [1, 2]);
    });

    test('list는 내 audio/ 폴더만 묻고, 여러 쪽으로 나뉜 목록을 이어 받아 uid만 돌려준다', () async {
      final queries = <Map<String, String>>[];
      final store = S3AudioStore(
        s3(
          MockClient((req) async {
            queries.add(req.url.queryParameters);
            if (req.url.queryParameters['continuation-token'] == null) {
              return http.Response(
                '<ListBucketResult>'
                '<Contents><Key>private/ap-northeast-2:who/audio/a1.wav</Key></Contents>'
                '<Contents><Key>private/ap-northeast-2:who/audio/b2.wav</Key></Contents>'
                '<NextContinuationToken>next&amp;1</NextContinuationToken>'
                '</ListBucketResult>',
                200,
              );
            }
            return http.Response(
              '<ListBucketResult>'
              '<Contents><Key>private/ap-northeast-2:who/audio/c3.wav</Key></Contents>'
              '</ListBucketResult>',
              200,
            );
          }),
        ),
      );
      expect(await store.list(), {'a1', 'b2', 'c3'});
      expect(queries.first['list-type'], '2');
      expect(queries.first['prefix'], 'private/ap-northeast-2:who/audio/');
      expect(queries.last['continuation-token'], 'next&1');
    });

    test('get: 404면 null, 오류면 BackupException', () async {
      expect(
        await S3AudioStore(s3(MockClient((_) async => http.Response('', 404))))
            .get('x'),
        isNull,
      );
      expect(
        () =>
            S3AudioStore(s3(MockClient((_) async => http.Response('', 403))))
                .get('x'),
        throwsA(isA<BackupException>()),
      );
    });
  });

  test('열쇠가 만료되면 로그인 토큰을 새로 받아 다시 연결한다 (1시간 넘게 켜 둔 앱)', () async {
    var credentialCalls = 0;
    final tokensSeen = <String>[];
    final client = MockClient((req) async {
      if (req.url.host.startsWith('cognito-identity')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final token = (body['Logins'] as Map).values.single as String;
        if (req.headers['X-Amz-Target']!.endsWith('GetId')) {
          return http.Response(
            jsonEncode({'IdentityId': 'ap-northeast-2:who'}),
            200,
          );
        }
        credentialCalls++;
        tokensSeen.add(token);
        if (token == 'old' && credentialCalls > 1)
          return http.Response('{"__type":"NotAuthorizedException"}', 400);
        return http.Response(
          jsonEncode({
            'IdentityId': 'ap-northeast-2:who',
            'Credentials': {
              'AccessKeyId': 'AKIA_TEST',
              'SecretKey': 'secret',
              'SessionToken': 'session-token',
              // 첫 열쇠는 이미 만료, 새 열쇠는 1시간 뒤 만료.
              'Expiration': token == 'old'
                  ? 0
                  : DateTime.now()
                            .add(const Duration(hours: 1))
                            .millisecondsSinceEpoch /
                        1000,
            },
          }),
          200,
        );
      }
      return http.Response('', 404); // S3: 백업 없음
    });
    var relogins = 0;
    final session = await CognitoCloudConnector(config, client).connect(
      const OidcLogin(issuer: 'accounts.google.com', idToken: 'old'),
      relogin: () async {
        relogins++;
        return const OidcLogin(issuer: 'accounts.google.com', idToken: 'new');
      },
    );
    expect(await session.store.read(), isNull);
    expect(relogins, 1);
    expect(tokensSeen, ['old', 'old', 'new']);
  });

  test('연결이 멈추면 기다리다 BackupException (S3·Cognito 모두)', () async {
    final stuck = MockClient((_) => Completer<http.Response>().future);
    final store = S3BackupStore(
      S3Client(
        stuck,
        config,
        identityId: 'ap-northeast-2:who',
        credentials: () async => creds,
        timeout: const Duration(milliseconds: 50),
      ),
    );
    await expectLater(store.read(), throwsA(isA<BackupException>()));
    final cognito = CognitoClient(
      stuck,
      config,
      timeout: const Duration(milliseconds: 50),
    );
    await expectLater(
      cognito.identityIdFor(
        const OidcLogin(issuer: 'accounts.google.com', idToken: 'x'),
      ),
      throwsA(isA<BackupException>()),
    );
  });
}
