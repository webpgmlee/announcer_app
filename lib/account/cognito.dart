import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'account_config.dart';
import 's3_backup_store.dart';

/// Cognito에 보여 줄 로그인 증명.
sealed class IdentityLogin {
  const IdentityLogin();

  /// Cognito `Logins` 칸에 넣을 값.
  Map<String, String> get logins;
}

/// 구글(`accounts.google.com`)·카카오(`kauth.kakao.com`)의 OpenID Connect ID 토큰.
class OidcLogin extends IdentityLogin {
  const OidcLogin({required this.issuer, required this.idToken});
  final String issuer;
  final String idToken;

  @override
  Map<String, String> get logins => {issuer: idToken};
}

/// 네이버: Lambda가 네이버 토큰을 확인하고 발급한 Cognito 개발자 인증 ID와 토큰.
class DeveloperLogin extends IdentityLogin {
  const DeveloperLogin({required this.identityId, required this.token});
  final String identityId;
  final String token;

  @override
  Map<String, String> get logins => {'cognito-identity.amazonaws.com': token};
}

/// Cognito가 준 임시 AWS 열쇠 (보통 1시간).
class AwsCredentials {
  const AwsCredentials({
    required this.accessKeyId,
    required this.secretKey,
    required this.sessionToken,
    required this.expiration,
  });
  final String accessKeyId;
  final String secretKey;
  final String sessionToken;
  final DateTime expiration;
}

/// Cognito Identity Pool 호출 (서명 없이 부르는 공개 API 두 개).
class CognitoClient {
  CognitoClient(
    this._http,
    this._config, {
    this.timeout = const Duration(seconds: 30),
  });
  final http.Client _http;
  final AccountConfig _config;

  /// 연결이 멈췄을 때 기다리는 최대 시간.
  final Duration timeout;

  Future<Map<String, dynamic>> _call(
    String action,
    Map<String, Object?> body,
  ) async {
    final http.Response res;
    try {
      res = await _http
          .post(
            Uri.parse(
              'https://cognito-identity.${_config.cognitoRegion}.amazonaws.com/',
            ),
            headers: {
              'Content-Type': 'application/x-amz-json-1.1',
              'X-Amz-Target': 'AWSCognitoIdentityService.$action',
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on Exception catch (e) {
      throw BackupException('Cognito에 연결하지 못했어요: $e');
    }
    if (res.statusCode != 200) {
      throw BackupException('Cognito가 거절했어요 (${res.statusCode}): ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<String> identityIdFor(IdentityLogin login) async => switch (login) {
    DeveloperLogin(:final identityId) => identityId,
    OidcLogin() =>
      (await _call('GetId', {
            'IdentityPoolId': _config.cognitoIdentityPoolId,
            'Logins': login.logins,
          }))['IdentityId']
          as String,
  };

  Future<AwsCredentials> credentialsFor(
    String identityId,
    IdentityLogin login,
  ) async {
    final r = await _call('GetCredentialsForIdentity', {
      'IdentityId': identityId,
      'Logins': login.logins,
    });
    final c = r['Credentials'] as Map<String, dynamic>;
    return AwsCredentials(
      accessKeyId: c['AccessKeyId'] as String,
      secretKey: c['SecretKey'] as String,
      sessionToken: c['SessionToken'] as String,
      expiration: DateTime.fromMillisecondsSinceEpoch(
        ((c['Expiration'] as num) * 1000).round(),
      ),
    );
  }
}

/// 네이버 토큰을 Cognito 개발자 인증 ID로 바꿔 주는 Lambda 함수.
class NaverAuthFunction {
  NaverAuthFunction(this._http, this._config);
  final http.Client _http;
  final AccountConfig _config;

  Future<DeveloperLogin> exchange(String naverAccessToken) async {
    final http.Response res;
    try {
      res = await _http
          .post(
            Uri.parse(_config.naverAuthFunctionUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'accessToken': naverAccessToken}),
          )
          .timeout(const Duration(seconds: 30));
    } on Exception catch (e) {
      throw BackupException('네이버 로그인 확인에 연결하지 못했어요: $e');
    }
    if (res.statusCode != 200) {
      throw BackupException('네이버 로그인을 확인하지 못했어요 (${res.statusCode})');
    }
    final r = jsonDecode(res.body) as Map<String, dynamic>;
    return DeveloperLogin(
      identityId: r['identityId'] as String,
      token: r['token'] as String,
    );
  }
}
