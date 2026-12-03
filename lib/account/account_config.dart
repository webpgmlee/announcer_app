/// 계정 백업 설정 값. 빌드할 때 `--dart-define-from-file=config/keys.json`으로 넣는다
/// (config/keys.json은 git에 올리지 않는다. 예시: config/keys.example.json).
/// 값이 비어 있으면 그 로그인 방식은 "준비 중"이다.
library;

enum AuthProvider {
  kakao('카카오'),
  naver('네이버'),
  google('Google');

  const AuthProvider(this.label);
  final String label;
}

class AccountConfig {
  const AccountConfig({
    this.kakaoNativeAppKey = '',
    this.naverClientId = '',
    this.naverClientSecret = '',
    this.naverClientName = '',
    this.googleServerClientId = '',
    this.cognitoIdentityPoolId = '',
    this.cognitoRegion = '',
    this.s3Bucket = '',
    this.naverAuthFunctionUrl = '',
  });

  static const fromEnvironment = AccountConfig(
    kakaoNativeAppKey: String.fromEnvironment('kakaoNativeAppKey'),
    naverClientId: String.fromEnvironment('naverClientId'),
    naverClientSecret: String.fromEnvironment('naverClientSecret'),
    naverClientName: String.fromEnvironment('naverClientName'),
    googleServerClientId: String.fromEnvironment('googleServerClientId'),
    cognitoIdentityPoolId: String.fromEnvironment('cognitoIdentityPoolId'),
    cognitoRegion: String.fromEnvironment('cognitoRegion'),
    s3Bucket: String.fromEnvironment('s3Bucket'),
    naverAuthFunctionUrl: String.fromEnvironment('naverAuthFunctionUrl'),
  );

  final String kakaoNativeAppKey;
  final String naverClientId;
  final String naverClientSecret;
  final String naverClientName;
  final String googleServerClientId;
  final String cognitoIdentityPoolId;
  final String cognitoRegion;
  final String s3Bucket;
  final String naverAuthFunctionUrl;

  /// 백업을 받아 둘 AWS 쪽 값이 모두 있다.
  bool get cloudReady =>
      cognitoIdentityPoolId.isNotEmpty &&
      cognitoRegion.isNotEmpty &&
      s3Bucket.isNotEmpty;

  bool isReady(AuthProvider p) =>
      cloudReady &&
      switch (p) {
        AuthProvider.kakao => kakaoNativeAppKey.isNotEmpty,
        AuthProvider.naver =>
          naverClientId.isNotEmpty &&
              naverClientSecret.isNotEmpty &&
              naverAuthFunctionUrl.isNotEmpty,
        AuthProvider.google => googleServerClientId.isNotEmpty,
      };
}
