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

/// S3 `private/<identityId>/backup.json.gz` (Cognito 임시 열쇠로 서명).
class S3BackupStore implements BackupStore {
  S3BackupStore(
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

  Uri get _uri => Uri.https(
    '${_config.s3Bucket}.s3.${_config.cognitoRegion}.amazonaws.com',
    '/private/$identityId/backup.json.gz',
  );

  Future<http.Response> _send(AWSHttpMethod method, {Uint8List? body}) async {
    final c = await _credentials();
    final signer = AWSSigV4Signer(
      credentialsProvider: AWSCredentialsProvider(
        AWSCredentials(c.accessKeyId, c.secretKey, c.sessionToken),
      ),
    );
    final signed = await signer.sign(
      AWSHttpRequest(
        method: method,
        uri: _uri,
        headers: {if (body != null) 'Content-Type': 'application/gzip'},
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

  @override
  Future<Uint8List?> read() async {
    final res = await _send(AWSHttpMethod.get);
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) {
      throw BackupException('백업을 읽지 못했어요 (${res.statusCode})');
    }
    return res.bodyBytes;
  }

  @override
  Future<void> write(Uint8List data) async {
    final res = await _send(AWSHttpMethod.put, body: data);
    if (res.statusCode != 200) {
      throw BackupException('백업을 올리지 못했어요 (${res.statusCode})');
    }
  }

  @override
  Future<void> delete() async {
    final res = await _send(AWSHttpMethod.delete);
    if (res.statusCode != 204 &&
        res.statusCode != 200 &&
        res.statusCode != 404) {
      throw BackupException('백업을 지우지 못했어요 (${res.statusCode})');
    }
  }
}
