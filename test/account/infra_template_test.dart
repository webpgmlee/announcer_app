import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final yaml = File('infra/account-backup.yaml').readAsStringSync();

  test('S3: 자기 폴더 목록 보기(ListBucket)를 허락해, 백업이 없을 때 403이 아니라 404를 받는다', () {
    expect(yaml, contains('s3:ListBucket'));
    expect(yaml, contains("Resource: !Sub 'arn:aws:s3:::\${BackupBucket}'"));
    expect(
      yaml,
      contains(
        "s3:prefix: !Sub 'private/\${!cognito-identity.amazonaws.com:sub}/*'",
      ),
    );
  });

  test('S3: 읽기·쓰기·지우기는 자기 폴더만', () {
    expect(
      yaml,
      contains(
        "Resource: !Sub 'arn:aws:s3:::\${BackupBucket}/private/\${!cognito-identity.amazonaws.com:sub}/*'",
      ),
    );
    expect(yaml, isNot(contains('s3:*')));
  });
}
