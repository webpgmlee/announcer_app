import 'dart:typed_data';

import 'package:aws_common/aws_common.dart';
import 'package:aws_signature_v4/aws_signature_v4.dart';
import 'package:http/http.dart' as http;

import 'account_config.dart';
import 'cognito.dart';

/// 백업이 실패했을 때 (네트워크, 권한, 서버 오류). [message]는 기록용이고 화면에는 짧은 안내만 띄운다.
class BackupException implements Exception {
  const BackupException(this.message);
  final String message;

  @override
  String toString() => 'BackupException: $message';
}

/// 계정 백업 파일 하나를 읽고 쓰는 곳.
abstract class BackupStore {
  /// 백업이 없으면 null.
  Future<Uint8List?> read();
  Future<void> write(Uint8List data);
  Future<void> delete();
}

/// Cognito 임시 열쇠로 서명해 S3 `private/<identityId>/` 아래 파일을 다루는 연결.
class S3Client {
  S3Client(
    this._http,
    this._config, {
    required this.identityId,
    required Future<AwsCredentials> Function() credentials,
    this.timeout = const Duration(seconds: 30),
  }) : _credentials = credentials;

  /// 연결이 멈췄을 때 기다리는 최대 시간.
  final Duration timeout;

  final http.Client _http;
  final AccountConfig _config;
  final String identityId;
  final Future<AwsCredentials> Function() _credentials;

  /// 내 폴더 안 [name]의 S3 주소 (예: `backup.json.gz`, `audio/<uid>.wav`).
  String keyFor(String name) => 'private/$identityId/$name';

  String get _host =>
      '${_config.s3Bucket}.s3.${_config.cognitoRegion}.amazonaws.com';

  Future<http.Response> send(
    AWSHttpMethod method, {
    String? key,
    Map<String, String> query = const {},
    Uint8List? body,
    String contentType = 'application/octet-stream',
  }) async {
    final uri = Uri.https(
      _host,
      key == null ? '/' : '/$key',
      query.isEmpty ? null : query,
    );
    final c = await _credentials();
    final signer = AWSSigV4Signer(
      credentialsProvider: AWSCredentialsProvider(
        AWSCredentials(c.accessKeyId, c.secretKey, c.sessionToken),
      ),
    );
    final signed = await signer.sign(
      AWSHttpRequest(
        method: method,
        uri: uri,
        headers: {if (body != null) 'Content-Type': contentType},
        body: body ?? const [],
      ),
      credentialScope: AWSCredentialScope(
        region: _config.cognitoRegion,
        service: AWSService.s3,
      ),
      serviceConfiguration: S3ServiceConfiguration(),
    );
    final req = http.Request(method.value, signed.uri)
      ..headers.addAll({
        for (final e in signed.headers.entries)
          if (e.key.toLowerCase() != 'host') e.key: e.value,
      });
    if (body != null) req.bodyBytes = body;
    try {
      return await _http
          .send(req)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on Exception catch (e) {
      throw BackupException('S3에 연결하지 못했어요: $e');
    }
  }

  /// 내 폴더 안 [prefix]로 시작하는 파일들의 S3 주소. 1000개가 넘으면 이어서 받는다.
  Future<List<String>> list(String prefix) async {
    final keys = <String>[];
    String? token;
    do {
      final res = await send(
        AWSHttpMethod.get,
        query: {
          'list-type': '2',
          'prefix': keyFor(prefix),
          'continuation-token': ?token,
        },
      );
      if (res.statusCode != 200) {
        throw BackupException('목록을 읽지 못했어요 (${res.statusCode})');
      }
      final xml = res.body;
      keys.addAll(
        RegExp(r'<Key>([^<]*)</Key>')
            .allMatches(xml)
            .map((m) => _unescape(m[1]!)),
      );
      final next = RegExp(
        r'<NextContinuationToken>([^<]*)</NextContinuationToken>',
      ).firstMatch(xml)?[1];
      token = next == null ? null : _unescape(next);
    } while (token != null);
    return keys;
  }

  static String _unescape(String s) => s
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');

  /// 지우기 응답이 "지웠거나 원래 없었다"인지.
  static bool deleted(int status) =>
      status == 204 || status == 200 || status == 404;
}

/// S3 `private/<identityId>/backup.json.gz`.
class S3BackupStore implements BackupStore {
  S3BackupStore(this._s3);
  final S3Client _s3;

  String get _key => _s3.keyFor('backup.json.gz');

  @override
  Future<Uint8List?> read() async {
    final res = await _s3.send(AWSHttpMethod.get, key: _key);
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) {
      throw BackupException('백업을 읽지 못했어요 (${res.statusCode})');
    }
    return res.bodyBytes;
  }

  @override
  Future<void> write(Uint8List data) async {
    final res = await _s3.send(
      AWSHttpMethod.put,
      key: _key,
      body: data,
      contentType: 'application/gzip',
    );
    if (res.statusCode != 200) {
      throw BackupException('백업을 올리지 못했어요 (${res.statusCode})');
    }
  }

  @override
  Future<void> delete() async {
    final res = await _s3.send(AWSHttpMethod.delete, key: _key);
    if (!S3Client.deleted(res.statusCode)) {
      throw BackupException('백업을 지우지 못했어요 (${res.statusCode})');
    }
  }
}
