# 계정 로그인·백업 준비하기

카카오·네이버·구글 로그인과 계정 백업을 켜려면 아래 순서대로 계정을 만들고 값을 받아
`config/keys.json`에 넣은 뒤 빌드합니다. 값이 비어 있는 로그인 방식은 앱에서 "준비 중"으로 보입니다.

- 패키지 이름(안드로이드): `kr.tg.announcer_app`
- 개인정보처리방침 주소: `https://webpgmlee.github.io/announcer_app/privacy.html`
- `config/keys.json`은 공개 저장소에 올리지 않습니다 (`.gitignore`에 들어 있음).

## 0. 서명 키 지문(SHA-1) 확인

구글·카카오에 안드로이드 앱을 등록할 때 APK 서명 지문이 필요합니다. 지금 시험판은 디버그 키로 서명합니다.

```
keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android
```

- SHA1 값: 구글에 등록
- 카카오 키 해시: SHA1을 base64로 바꾼 값 (카카오 개발자 문서의 "키 해시" 안내 참고)

정식 서명 키로 바꾸면 그 키의 지문도 함께 등록해야 합니다.

## 1. 구글

1. Google Cloud 콘솔에서 프로젝트를 만들고 "OAuth 동의 화면"을 설정합니다 (앱 이름 My Diction, 개인정보처리방침 주소 입력).
2. "사용자 인증 정보 > OAuth 클라이언트 ID"를 두 개 만듭니다.
   - **Android**: 패키지 이름 `kr.tg.announcer_app`, SHA-1 지문
   - **웹 애플리케이션**: 이 클라이언트 ID가 `googleServerClientId`이고, AWS 템플릿의 `GoogleClientId`에도 같은 값을 씁니다.

## 2. 카카오

1. 카카오 개발자 콘솔에서 애플리케이션을 추가합니다.
2. "앱 키"에서 **네이티브 앱 키** → `kakaoNativeAppKey`.
3. "플랫폼 > Android"에 패키지 이름과 키 해시를 등록합니다.
4. "카카오 로그인"을 켜고, **OpenID Connect 활성화**를 켭니다 (ID 토큰이 있어야 백업이 됩니다).
5. "동의 항목"에서 닉네임·프로필 사진을 선택 동의로 둡니다 (화면 표시용, 백업하지 않음).
6. AWS 템플릿의 `KakaoAppKey`에는 카카오 ID 토큰의 `aud` 값(카카오 문서 기준 앱 키)을 넣습니다.
   로그인 뒤 ID 토큰을 jwt.io 같은 곳에서 열어 `aud` 값을 확인할 수 있습니다.

## 3. 네이버

1. 네이버 개발자 센터에서 "애플리케이션 등록 > 네이버 로그인"을 고릅니다.
2. 제공 정보: 별명, 프로필 사진(화면 표시용).
3. 환경: Android, 패키지 이름 `kr.tg.announcer_app`.
4. 받은 **Client ID** → `naverClientId`, **Client Secret** → `naverClientSecret`.

## 4. AWS

1. AWS 계정을 만들고 콘솔 오른쪽 위 리전을 **서울(ap-northeast-2)** 로 바꿉니다.
2. CloudFormation > 스택 생성 > 템플릿 파일 업로드: `infra/account-backup.yaml`.
3. 매개변수에 `GoogleClientId`(구글 웹 클라이언트 ID), `KakaoAppKey`를 넣고 만듭니다.
   IAM 역할을 만든다는 확인 상자에 체크해야 합니다.
4. 다 만들어지면 "출력" 탭의 값을 옮겨 적습니다.
   - `IdentityPoolId` → `cognitoIdentityPoolId`
   - `BucketName` → `s3Bucket`
   - `NaverAuthFunctionUrl` → `naverAuthFunctionUrl`

비용: 사용자가 적으면 S3·Cognito·Lambda 모두 무료 범위 안입니다. 백업 하나는 보통 수십 KB입니다.

## 5. 앱에 넣고 빌드

`config/keys.example.json`을 `config/keys.json`으로 복사해 값을 채운 뒤:

```
flutter build apk --release --dart-define-from-file=config/keys.json
```

키를 넣지 않고 빌드하면(`flutter build apk --release`) 로그인 버튼이 "준비 중"으로 보이고 나머지 기능은 그대로입니다.

## 6. 확인

1. 설정 > 계정에서 로그인 → 이름이 보이는지.
2. "지금 백업" → "백업했어요".
3. 다른 폰(또는 앱을 지웠다 다시 깐 폰)에서 같은 계정으로 로그인 → "백업을 불러와 이 폰 기록과 합칠까요?" → 합치기.
4. AWS S3 버킷에 `private/<ID>/backup.json.gz`가 생겼는지.
