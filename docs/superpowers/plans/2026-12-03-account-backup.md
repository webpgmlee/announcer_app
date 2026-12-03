# 계정 로그인과 기록 백업 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 설정에서 카카오·네이버·구글로 로그인하면 글 기록을 S3(내 계정 폴더)에 백업하고, 다른 폰에서 불러와 합친다.

**Architecture:** 모든 기록에 폰 공통 고유 번호(uid)와 고친 시각·지운 표시를 붙이고(DB v9), 기록 전체를 JSON 스냅샷으로 만들어 합치는 규칙을 순수 Dart로 둔다. 로그인 토큰은 Cognito Identity Pool이 임시 AWS 열쇠로 바꿔 주고(네이버는 Lambda 경유), 앱은 그 열쇠로 S3 `private/<identityId>/backup.json.gz`를 읽고 쓴다. 네트워크 코드는 모두 `lib/account/` 안에만 둔다.

**Tech Stack:** Flutter 3.50 / Dart 3.14, sqflite, Riverpod 3, `http`, `aws_signature_v4`, `google_sign_in`, `kakao_flutter_sdk_user`, `flutter_naver_login`, AWS CloudFormation(S3·Cognito·IAM·Lambda Node.js 20).

**Spec:** `docs/superpowers/specs/2026-12-03-account-backup-design.md`

## Global Constraints

- 녹음 소리(WAV)와 녹음 파일 경로는 백업에 넣지 않는다. 불러온 연습 기록의 `audio_path`는 빈 문자열.
- 로그인 전에는 어떤 네트워크 요청도 하지 않는다.
- 이름·이메일·프로필 사진은 백업에 넣지 않는다 (화면 표시용으로 폰 settings에만).
- 비밀 값은 `config/keys.json`(gitignore)에만. `config/keys.example.json`만 커밋.
- 키가 빈 로그인 방식은 버튼을 흐리게 하고 "준비 중"을 붙인다.
- DB는 추가만 하는 이전(v9). 기존 데이터는 지우지 않는다.
- 리전 `ap-northeast-2`, S3 키 `private/<identityId>/backup.json.gz`, 네이버 개발자 공급자 이름 `login.mydiction.naver`.
- 기본 원고·폴더 uid: 기본 원고 `default-heavy-rain`, 뉴스 원고 `news-<newsLibrary 인덱스>`, 기본 폴더 `folder-<이름>`.
- 개인정보처리방침 문의처: https://github.com/webpgmlee/announcer_app/issues , 시행일 2026-12-03.
- 출시 점검: firebase·azure 금지 유지, `package:http`·`aws_signature_v4` import는 `lib/account/` 안에서만 허용, "발음 점수"/"발음 채점" 금지 유지.
- 사용자에게 보이는 글은 모두 한국어.

## Review Focus

1. 백업 중 네트워크가 끊기거나 S3가 오류를 내면: 폰 기록은 그대로이고 "백업하지 못했어요. 잠시 후 다시 시도해 주세요." 알림이 뜬다 (Task 4 테스트).
2. 두 폰에서 같은 원고를 각각 고치고 각각 녹음했다가 합치면: 원고는 나중에 고친 쪽, 녹음 기록은 양쪽 모두 남는다 (Task 2 테스트).
3. 두 폰 모두 기본 원고 37개가 있는 상태에서 합치면: 원고가 74개가 되지 않는다 (Task 1·2 테스트).
4. 다른 폰에서 불러온 연습 기록(녹음 파일 없음)을 열면: 결과 화면이 열리고 재생 버튼이 없으며 오류가 없다 (Task 5 테스트).
5. 같은 원고·같은 어절에 두 폰이 각각 메모를 달았을 때(메모 표의 (script_id, word_index) 유일 조건): 합치기가 실패하지 않고 나중 메모가 남는다 (Task 2 테스트).

---

### Task 1: 기록 고유 번호, 고친 시각, 지운 표시 (DB v9)

**Files:**
- Create: `lib/data/sync_meta.dart`
- Modify: `lib/data/database.dart` (v9 이전 추가), `lib/data/models.dart` (Script·Folder·PracticeSession·Memo에 `uid`), `lib/data/script_repository.dart`, `lib/data/session_repository.dart`, `lib/data/memo_repository.dart`, `lib/data/folder_repository.dart`, `lib/data/challenge_repository.dart`, `lib/data/default_scripts.dart`, `lib/data/news_library.dart`
- Test: `test/data/sync_meta_test.dart`, `test/data/repository_test.dart` (이전 테스트 추가)

**Interfaces:**
- Produces (`lib/data/sync_meta.dart`):
  - `String newUid()` — 무작위 UUID v4 문자열 (`Random.secure`, 패키지 추가 없음).
  - `Future<void> recordDeletion(DatabaseExecutor db, String table, String uid, {DateTime? at})` — `deletions(uid TEXT PRIMARY KEY, tbl TEXT NOT NULL, deleted_at INTEGER NOT NULL)`에 넣는다(있으면 시각만 갱신).
  - `Future<void> markChanged(DatabaseExecutor db, {DateTime? at})` — settings `local_changed_at`을 지금(ms)으로.
  - `Future<DateTime?> localChangedAt(DatabaseExecutor db)`
- Produces (모델): `Script.uid`, `Folder.uid`, `PracticeSession.uid`, `Memo.uid` 모두 `String?` (저장할 때 비어 있으면 `newUid()`).
- Produces (저장소): `FolderRepository.add(String name, {String? uid})`. 모든 쓰기 메서드(add·delete·rename·setPauses·markCompleted·setLanguage·moveToFolder·duplicate·save·updateMarks·challenge add)는 `markChanged`를 부르고, scripts·folders·memos를 바꾸면 `updated_at`을 지금으로 둔다. delete는 지운 행(원고를 지우면 그 원고의 sessions·memos 포함)마다 `recordDeletion`.

- [ ] **Step 1: 실패하는 테스트를 쓴다** — `test/data/sync_meta_test.dart`

```dart
test('newUid는 UUID v4 모양이고 매번 다르다', () {
  final a = newUid(), b = newUid();
  expect(a, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  expect(a, isNot(b));
});
test('원고를 추가하면 uid·updated_at이 생기고 바뀐 시각이 기록된다', () async {
  final id = await scripts.add(Script(title: 't', body: '본문', createdAt: DateTime(2026)));
  final row = (await db.query('scripts', where: 'id = ?', whereArgs: [id])).single;
  expect(row['uid'], isNotNull);
  expect(row['updated_at'], isNotNull);
  expect(await localChangedAt(db), isNotNull);
});
test('원고를 지우면 원고·녹음·메모의 지운 표시가 남는다', () async {
  // 원고 1, 녹음 1, 메모 1을 만든 뒤 scripts.delete
  final dels = await db.query('deletions');
  expect(dels.map((r) => r['tbl']).toSet(), {'scripts', 'sessions', 'memos'});
});
test('setPauses는 updated_at을 앞으로 옮긴다', () async { /* 고치기 전후 updated_at 비교: 뒤가 더 크다 */ });
test('기본 원고·뉴스 원고·기본 폴더는 정해진 uid를 쓴다', () async {
  await seedDefaultScripts(db, scripts);
  await seedNewsLibrary(db, scripts, folders);
  final uids = (await db.query('scripts', columns: ['uid'])).map((r) => r['uid']).toSet();
  expect(uids, containsAll(['default-heavy-rain', 'news-0', 'news-35']));
  final fuids = (await db.query('folders', columns: ['uid'])).map((r) => r['uid']).toSet();
  expect(fuids, containsAll(['folder-경제', 'folder-시사', 'folder-연예', 'folder-스포츠']));
});
```

`test/data/repository_test.dart`에 추가:

```dart
test('v8 DB를 v9로 올리면 모든 행에 uid가 붙고, 기본 원고는 정해진 uid를 받는다', () async {
  // version: 8로 열어 뉴스 원고 0번과 같은 제목·본문의 행, 사용자 원고 1개, 폴더 '경제'·'내 폴더'를 넣고 닫는다
  // 다시 열어:
  expect(byTitle[newsLibrary[0].title]!['uid'], 'news-0');
  expect(byTitle['내 원고']!['uid'], isNot(startsWith('news-')));
  expect(folderUids['경제'], 'folder-경제');
  expect(await db.query('deletions'), isEmpty);
});
```

- [ ] **Step 2: 실패 확인** — Run: `flutter test test/data/sync_meta_test.dart test/data/repository_test.dart` / Expected: `newUid` 없음 등으로 FAIL.

- [ ] **Step 3: 구현**
  - `database.dart` v9: scripts·folders·sessions·memos·challenge_results에 `uid TEXT` 추가 후 각 표 `CREATE UNIQUE INDEX <표>_uid ON <표>(uid)`; scripts·folders·memos에 `updated_at INTEGER`; `deletions` 표 생성. 기존 행 채우기: 제목·본문이 `newsLibrary[i]`와 같으면 `news-i`, `defaultScripts`의 원고와 같으면 `default-heavy-rain`, 이름이 `defaultFolderNames`면 `folder-<이름>`, 나머지는 `newUid()`. `updated_at`은 `created_at`으로 채운다. `currentSchemaVersion = 9`.
  - `defaultScripts`의 원고에 `uid: 'default-heavy-rain'`, `seedNewsLibrary`는 `uid: 'news-$i'`, 기본 폴더는 `folders.add(c, uid: 'folder-$c')`.
  - 버전을 고정해 둔 기존 테스트("스키마 버전은 N")는 `greaterThanOrEqualTo`로 둔다.

- [ ] **Step 4: 통과 확인** — Run: `flutter test` / Expected: 모두 PASS.

- [ ] **Step 5: Commit** — `git commit -m "feat: stable record ids, edit times and deletion marks (db v9)"`

---

### Task 2: 백업 파일 만들기와 합치기

**Files:**
- Create: `lib/account/snapshot.dart`
- Test: `test/account/snapshot_test.dart`

**Interfaces:**
- Consumes: Task 1의 uid·updated_at·deletions 표, `markChanged`.
- Produces:
  - `class BackupSnapshot { final int version; final DateTime exportedAt; final List<Map<String, Object?>> scripts, folders, memos, sessions, challenges, deletions; final Map<String, String> settings; Map<String, Object?> toJson(); factory BackupSnapshot.fromJson(Map<String, Object?>); }` — `version`은 1. 모르는 버전이면 `FormatException('지원하지 않는 백업이에요')`.
  - `Future<BackupSnapshot> exportSnapshot(Database db, {DateTime? now})`
  - `Uint8List encodeSnapshot(BackupSnapshot s)` / `BackupSnapshot decodeSnapshot(Uint8List gz)` — JSON + gzip (`dart:io` `gzip`).
  - `class MergeReport { final int added, updated, deleted; }`
  - `Future<MergeReport> mergeSnapshot(Database db, BackupSnapshot remote)` — 한 트랜잭션.

스냅샷 행 모양(키는 표 열 이름을 따르되, 폰마다 다른 정수 id 대신 uid로 잇는다):
- scripts: `uid, title, body, category, difficulty, is_premium, folder_uid, completed_at, language, pause_json, created_at, updated_at`
- folders: `uid, name, created_at, updated_at`
- memos: `uid, script_uid, word_index, kind, text, created_at, updated_at`
- sessions: `uid, script_uid, elapsed_ms, spm, pitch_json, marks_json, transcript, created_at` (audio_path 없음)
- challenges: `uid, challenge_key, script_uid, score, accuracy, speed, stars, created_at` — `challenge_key`가 `script:<id>`면 `script_uid`에 그 원고 uid를 넣고 키는 `script:`로 비운다; 받을 때 이 폰 원고 id로 다시 만든다.
- settings: `pace`, `pace_en`, `theme_mode` 키만.
- deletions: `uid, tbl, deleted_at`

합치기 규칙 (스펙 그대로):
- 이 폰에 없는 uid → 추가 (sessions의 `audio_path`는 `''`).
- 둘 다 있으면 `updated_at`이 더 큰 쪽 내용으로 (sessions·challenges는 그대로 둔다).
- 지운 표시의 `deleted_at`이 기록의 `updated_at`(없으면 `created_at`)보다 늦으면 이 폰에서 지운다. 받은 지운 표시는 이 폰 `deletions`에도 넣는다.
- 메모가 uid는 달라도 (script, word_index)가 같으면 `updated_at`이 큰 쪽을 남기고 그 uid를 쓴다.
- settings는 이 폰에 그 키가 없을 때만 넣는다.
- 원고의 `folder_uid`·메모·녹음의 `script_uid`가 이 폰에 없으면 (폴더는 null로, 메모·녹음은 건너뜀).

- [ ] **Step 1: 실패하는 테스트를 쓴다** — 두 개의 메모리 DB(폰 A, 폰 B)를 열고:

```dart
test('스냅샷은 녹음 파일 경로와 이름·이메일을 담지 않는다', () async {
  final json = jsonEncode((await exportSnapshot(a)).toJson());
  expect(json, isNot(contains('.wav')));
  expect(json, isNot(contains('audio_path')));
});
test('encode→decode 하면 같은 내용', () async { /* toJson 비교 */ });
test('모르는 버전이면 FormatException', () { expect(() => BackupSnapshot.fromJson({'version': 99}), throwsFormatException); });
test('B의 새 원고·녹음·메모가 A로 들어오고, 녹음은 소리 없이 들어온다', () async {
  final r = await mergeSnapshot(a, await exportSnapshot(b));
  expect(r.added, greaterThan(0));
  expect(session.audioPath, '');
});
test('기본 원고 37개가 양쪽에 있어도 합친 뒤 37개', () async {
  // 두 DB 모두 seedDefaultScripts + seedNewsLibrary
  await mergeSnapshot(a, await exportSnapshot(b));
  expect((await ScriptRepository(a, SessionRepository(a)).all()).length, 37);
  expect((await FolderRepository(a).all()).length, 4);
});
test('같은 원고를 양쪽에서 고치면 나중에 고친 쪽, 녹음은 양쪽 모두', () async { ... });
test('B에서 지운 원고는 A에서도 지워진다 (A가 그 뒤에 고치지 않았으면)', () async { ... });
test('A가 지운 뒤에 B가 고쳤으면 남는다', () async { ... });
test('같은 원고·같은 어절의 메모가 양쪽에 있으면 실패하지 않고 나중 메모가 남는다', () async { ... });
test('설정은 이 폰 값을 지키고 없을 때만 채운다', () async { ... });
test('원고 도전 기록은 원고 uid로 이어져 이 폰의 원고 키로 들어온다', () async {
  expect((await ChallengeRepository(a).best()).keys, contains(scriptKey(localIdOfSameScript)));
});
test('합치기를 두 번 해도 늘어나지 않는다', () async { ... });
```

- [ ] **Step 2: 실패 확인** — Run: `flutter test test/account/snapshot_test.dart` / Expected: FAIL (파일 없음).
- [ ] **Step 3: 위 Interfaces대로 `lib/account/snapshot.dart` 구현.**
- [ ] **Step 4: 통과 확인** — Run: `flutter test` / Expected: PASS.
- [ ] **Step 5: Commit** — `git commit -m "feat: backup snapshot export and merge"`

---

### Task 3: AWS 연결 (설정 값, Cognito, 네이버 함수, S3)

**Files:**
- Create: `lib/account/account_config.dart`, `lib/account/cognito.dart`, `lib/account/s3_backup_store.dart`, `config/keys.example.json`
- Modify: `pubspec.yaml` (`http`, `aws_signature_v4`), `.gitignore` (`config/keys.json`), `tool/check_release.dart`
- Test: `test/account/cognito_test.dart`, `test/account/s3_backup_store_test.dart`, `test/tool/check_release_test.dart`(없으면 생성)

**Interfaces:**
- Produces:
  - `enum AuthProvider { kakao, naver, google }`
  - `class AccountConfig { kakaoNativeAppKey, naverClientId, naverClientSecret, naverClientName, googleServerClientId, cognitoIdentityPoolId, cognitoRegion, s3Bucket, naverAuthFunctionUrl : String; static const AccountConfig fromEnvironment; bool get cloudReady; bool isReady(AuthProvider p); }` — 각 값은 `String.fromEnvironment('<이름>')`. `cloudReady`는 풀 ID·리전·버킷이 모두 있을 때. `isReady`는 cloudReady && 그 방식 키가 있을 때(네이버는 함수 주소까지).
  - `sealed class IdentityLogin`; `class OidcLogin extends IdentityLogin { final String issuer; final String idToken; }` (구글 `accounts.google.com`, 카카오 `kauth.kakao.com`); `class DeveloperLogin extends IdentityLogin { final String identityId; final String token; }` (네이버, Cognito 키 `cognito-identity.amazonaws.com`).
  - `class AwsCredentials { accessKeyId, secretKey, sessionToken : String; DateTime expiration; }`
  - `class CognitoClient { CognitoClient(http.Client, AccountConfig); Future<String> identityIdFor(IdentityLogin); Future<AwsCredentials> credentialsFor(String identityId, IdentityLogin); }` — `POST https://cognito-identity.<region>.amazonaws.com/`, 헤더 `Content-Type: application/x-amz-json-1.1`, `X-Amz-Target: AWSCognitoIdentityService.GetId` / `.GetCredentialsForIdentity`. DeveloperLogin이면 GetId를 부르지 않고 그 identityId를 쓴다.
  - `class NaverAuthFunction { NaverAuthFunction(http.Client, AccountConfig); Future<DeveloperLogin> exchange(String naverAccessToken); }` — `POST <naverAuthFunctionUrl>` JSON `{"accessToken": ...}` → `{"identityId","token"}`.
  - `abstract class BackupStore { Future<Uint8List?> read(); Future<void> write(Uint8List data); Future<void> delete(); }`
  - `class S3BackupStore implements BackupStore { S3BackupStore(http.Client, AccountConfig, {required String identityId, required Future<AwsCredentials> Function() credentials}); }` — 키 `private/<identityId>/backup.json.gz`, `aws_signature_v4`로 서명, 404면 `read()`가 null, 그 밖의 오류는 `BackupException(message)`.
  - `class BackupException implements Exception { final String message; }`

- [ ] **Step 1: 실패하는 테스트** — `package:http/testing.dart`의 `MockClient`로:

```dart
test('GetId → GetCredentialsForIdentity 순서로 부르고 로그인 토큰을 넣는다', () async {
  // 첫 요청 헤더 X-Amz-Target == 'AWSCognitoIdentityService.GetId', body.Logins == {'kauth.kakao.com': 'tok'}
  // 두 번째 'AWSCognitoIdentityService.GetCredentialsForIdentity'
  expect(creds.accessKeyId, 'AKIA_TEST');
});
test('네이버(DeveloperLogin)는 GetId 없이 cognito-identity.amazonaws.com 키로 열쇠를 받는다', () async { ... });
test('S3 read: 404면 null, 200이면 본문', () async { ... });
test('S3 요청은 private/<identityId>/backup.json.gz로 가고 Authorization·x-amz-security-token 헤더가 있다', () async { ... });
test('S3 500이면 BackupException', () async { ... });
test('키가 비면 isReady(kakao)는 false', () { expect(const AccountConfig(/* 빈 값 */).isReady(AuthProvider.kakao), isFalse); });
```

출시 점검 테스트: `lib/screens/x.dart`에 `import 'package:http/http.dart'`가 있으면 위반, `lib/account/x.dart`면 통과 (check_release의 검사 함수를 파일 목록을 받아 결과를 돌려주는 함수로 꺼내 테스트).

- [ ] **Step 2: 실패 확인** — Run: `flutter test test/account test/tool` / Expected: FAIL.
- [ ] **Step 3: 구현** — `flutter pub add http aws_signature_v4`. `config/keys.example.json`에 위 9개 키를 빈 문자열로. check_release: `name == 'http'` 금지 줄을 지우고, `package:http/`·`package:aws_signature_v4/` import가 `lib/account/` 밖에 있으면 `금지 위치의 네트워크 import`로 보고.
- [ ] **Step 4: 통과 확인** — Run: `flutter test && dart run tool/check_release.dart` / Expected: PASS, `출시 점검 통과`.
- [ ] **Step 5: Commit** — `git commit -m "feat: cognito and s3 clients for account backup"`

---

### Task 4: 로그인 방식, 계정 상태, 백업 서비스, 자동 백업

**Files:**
- Create: `lib/account/sign_in.dart`, `lib/account/backup_service.dart`, `lib/account/account_controller.dart`
- Modify: `pubspec.yaml` (`google_sign_in`, `kakao_flutter_sdk_user`, `flutter_naver_login`), `lib/providers.dart`, `lib/main.dart` (카카오 SDK 초기화, 키 있을 때만), `lib/app.dart` (앱이 뒤로 갈 때 자동 백업), `test/helpers.dart` (가짜 계정)
- Test: `test/account/backup_service_test.dart`, `test/account/account_controller_test.dart`

**Interfaces:**
- Consumes: Task 2 `exportSnapshot/encodeSnapshot/decodeSnapshot/mergeSnapshot/MergeReport`, Task 3 전부, Task 1 `localChangedAt`.
- Produces:
  - `class SignInResult { final IdentityLogin login; final String? displayName; final String? photoUrl; }`
  - `abstract class ProviderSignIn { AuthProvider get provider; Future<SignInResult> signIn(); Future<SignInResult?> restore(); Future<void> signOut(); }` — `restore()`는 앱을 다시 켰을 때 조용히 다시 로그인(구글 `signInSilently`, 카카오 저장된 토큰, 네이버 현재 토큰). 구현: `GoogleProviderSignIn`, `KakaoProviderSignIn`, `NaverProviderSignIn` (네이버는 `NaverAuthFunction.exchange`로 DeveloperLogin을 만든다). 이 세 구현은 얇게 두고 테스트하지 않는다(폰에서 확인).
  - `class BackupService { BackupService(Database db, BackupStore store); Future<bool> hasRemote(); Future<DateTime> backup({DateTime? now}); Future<MergeReport?> restore(); Future<void> deleteRemote(); Future<bool> needsBackup(); }` — `backup`: 원격을 읽어 있으면 합친 뒤, 내보내서 올리고 settings `last_backup_at`을 쓴다. `needsBackup`: `local_changed_at > last_backup_at`(없으면 true).
  - `class AccountState { final AuthProvider? provider; final String? name; final String? photoUrl; final DateTime? lastBackupAt; final bool busy; final String? message; final bool askRestore; bool get signedIn; }`
  - `final accountProvider = NotifierProvider<AccountController, AccountState>(...)`; `AccountController` 메서드: `Future<void> signIn(AuthProvider p)`, `Future<void> backupNow()`, `Future<void> restore()`, `Future<void> declineRestore()`, `Future<void> signOut()`, `Future<void> deleteBackup()`, `Future<void> autoBackup()`.
  - providers: `accountConfigProvider`(기본 `AccountConfig.fromEnvironment`), `signInsProvider`(`Map<AuthProvider, ProviderSignIn>`), `backupStoreFactoryProvider`(`BackupStore Function(String identityId, IdentityLogin)`), 테스트에서 가짜로 바꾼다.
  - 로그인한 방식·이름·사진·identityId는 settings(`account_provider`, `account_name`, `account_photo`, `account_identity`)에 두고 앱을 켤 때 `restore()`로 되살린다. 로그아웃하면 지운다(기록은 그대로).

메시지(정확한 글):
- 로그인 직후 원격 백업이 있으면 `askRestore = true` (화면이 "백업을 불러와 이 폰 기록과 합칠까요?"를 묻는다).
- 백업 성공: `백업했어요`. 실패: `백업하지 못했어요. 잠시 후 다시 시도해 주세요.`
- 불러오기 성공: `백업을 합쳤어요 (새로 {added}개, 바뀐 것 {updated}개)`. 실패: `백업을 불러오지 못했어요.`
- 로그인 실패·취소: `로그인하지 못했어요` (취소면 메시지 없음).
- 백업 지우기: `계정 백업을 지웠어요`.

- [ ] **Step 1: 실패하는 테스트** — 메모리 DB + 메모리 `FakeBackupStore`(바이트를 들고 있고, `fail = true`면 `BackupException`) + `FakeSignIn`:

```dart
test('backup은 원격을 먼저 합친 뒤 올린다 (두 폰 번갈아 써도 안 사라짐)', () async { ... });
test('저장소 오류면 폰 기록은 그대로이고 BackupException', () async {
  store.fail = true;
  await expectLater(service.backup(), throwsA(isA<BackupException>()));
  expect(await countScripts(db), before);
});
test('needsBackup: 고친 뒤 true, 백업 뒤 false', () async { ... });
test('로그인하면 settings에 방식·이름이 남고, 원격이 있으면 askRestore', () async { ... });
test('로그인하지 않았으면 autoBackup은 저장소를 부르지 않는다', () async { expect(store.calls, 0); });
test('백업 실패 메시지', () async { expect(state.message, '백업하지 못했어요. 잠시 후 다시 시도해 주세요.'); });
test('로그아웃하면 계정 정보만 지우고 원고는 그대로', () async { ... });
test('앱을 다시 켜면 restore()로 로그인 상태가 돌아온다', () async { ... });
```

- [ ] **Step 2: 실패 확인** — Run: `flutter test test/account` / Expected: FAIL.
- [ ] **Step 3: 구현** — `flutter pub add google_sign_in kakao_flutter_sdk_user flutter_naver_login`. `app.dart`: `AppLifecycleListener(onPause: () => ref.read(accountProvider.notifier).autoBackup())`. `main.dart`: `kakaoNativeAppKey`가 있을 때만 `KakaoSdk.init`.
- [ ] **Step 4: 통과 확인** — Run: `flutter test` / Expected: PASS.
- [ ] **Step 5: Commit** — `git commit -m "feat: sign-in providers, account state and backup service"`

---

### Task 5: 설정 화면 계정 칸, 개인정보처리방침 화면, 문구

**Files:**
- Create: `lib/account/privacy_policy.dart` (방침 글 상수), `lib/screens/privacy_policy_screen.dart`, `lib/widgets/sign_in_buttons.dart`
- Modify: `lib/screens/settings_screen.dart`, `lib/screens/result_screen.dart` (녹음 없는 기록), `tool/preview/render_screens.dart`
- Test: `test/screens/settings_account_test.dart`, `test/screens/result_view_test.dart`

**Interfaces:**
- Consumes: Task 4 `accountProvider`, `AccountState`, `AuthProvider`, `accountConfigProvider`.
- Produces: `const privacyPolicySections = <({String title, String body})>[...]` (Task 6 웹 페이지가 같은 글을 쓴다), `PrivacyPolicyScreen`, `SignInButton({required AuthProvider provider, required bool ready, required VoidCallback onTap})`.

화면 글(정확한 글):
- 로그인 전 안내: `로그인하면 원고와 연습 기록을 내 계정에 백업해요 (녹음 소리 제외)`
- 버튼: `카카오로 시작하기`(배경 #FEE500, 글 #191919), `네이버로 시작하기`(배경 #03C75A, 글 흰색), `Google로 시작하기`(흰 배경, 테두리). 키가 없으면 흐리게 + 뒤에 ` · 준비 중`, 눌러도 아무 일 없음.
- 로그인 후: `<이름> · <카카오|네이버|Google>`, `마지막 백업 MM.dd HH:mm`(없으면 `아직 백업하지 않았어요`), 버튼 `지금 백업`, `백업 불러오기`, 줄 `로그아웃`, `백업 지우기`(확인 창 `계정 백업을 지울까요? 이 폰 기록은 그대로 남아요.`).
- 불러오기 묻기 창: `백업을 불러와 이 폰 기록과 합칠까요?` 버튼 `합치기` / `나중에`.
- 개인정보 칸: `녹음 소리와 음성 인식은 폰 안에서만 처리해요.` / `로그인하면 원고와 연습 기록(글·수치)을 내 계정 백업에 저장해요.` + 줄 `개인정보처리방침` → `PrivacyPolicyScreen`.
- 방침 항목(제목): 수집하는 정보, 수집하지 않는 정보, 이용 목적, 보관 위치와 기간, 지우는 방법, 제3자 제공과 처리 위탁, 문의, 시행일 — 내용은 스펙 "개인정보처리방침" 절과 Global Constraints 값.

- [ ] **Step 1: 실패하는 테스트** — `store.overrides`에 가짜 계정 provider를 넣어:

```dart
testWidgets('키가 없으면 세 버튼 모두 준비 중이고 눌러도 로그인하지 않는다', ...);
testWidgets('카카오 키가 있으면 누르면 로그인되고 이름·마지막 백업이 보인다', ...);
testWidgets('원격 백업이 있으면 합칠지 묻고, 합치기를 누르면 restore', ...);
testWidgets('백업 지우기는 확인을 받는다', ...);
testWidgets('개인정보처리방침이 열리고 문의처 링크 글이 있다', (t) async {
  expect(find.textContaining('github.com/webpgmlee/announcer_app/issues'), findsOneWidget);
});
testWidgets('녹음 파일이 없는 기록(audioPath 빈 값)은 결과 화면에 재생 버튼이 없고 오류가 없다', ...); // result_view_test
```

- [ ] **Step 2: 실패 확인** — Run: `flutter test test/screens` / Expected: FAIL.
- [ ] **Step 3: 구현** — 결과 화면은 `audioPath.isEmpty || !File(audioPath).existsSync()`면 재생 줄 대신 `이 폰에 녹음 파일이 없어요` 글.
- [ ] **Step 4: 통과 확인** — Run: `flutter test && dart run tool/check_release.dart` / Expected: PASS. 미리보기: `flutter test --update-goldens tool/preview/render_screens.dart`에 로그인 전·후 설정 화면 추가해 눈으로 확인.
- [ ] **Step 5: Commit** — `git commit -m "feat: account section, privacy policy screen and wording"`

---

### Task 6: 키 연결, 안드로이드 설정, AWS 템플릿, 안내 문서, 웹 방침 페이지

**Files:**
- Create: `infra/account-backup.yaml` (CloudFormation), `infra/naver-auth/index.mjs` (템플릿에 인라인으로도 넣음), `docs/account-setup.md`, `web_download/privacy.html`
- Modify: `android/app/build.gradle.kts` (`config/keys.json`을 읽어 manifestPlaceholders: `kakaoScheme`=`kakao<키>`, `naverClientId`, `naverClientSecret`, `naverClientName`), `android/app/src/main/AndroidManifest.xml` (카카오 로그인 Activity·스킴, 네이버 SDK meta-data — 각 패키지 안내대로), `web_download/index.html` (개인정보 칸 문구 + 방침 링크, 사용 방법에 로그인·백업 한 줄)

템플릿 내용:
- Parameters: `GoogleClientId`, `KakaoAppKey`(카카오 ID 토큰 aud), `KakaoThumbprint`(OIDC 공급자 지문).
- S3 버킷: 공개 차단 4개 모두 켬, SSE-S3 암호화.
- `AWS::IAM::OIDCProvider` `https://kauth.kakao.com` (ClientIdList `[KakaoAppKey]`).
- Identity Pool: `AllowUnauthenticatedIdentities: false`, `SupportedLoginProviders: {accounts.google.com: GoogleClientId}`, `OpenIdConnectProviderARNs: [카카오]`, `DeveloperProviderName: login.mydiction.naver`.
- 인증 역할: `s3:GetObject/PutObject/DeleteObject` on `arn:aws:s3:::<버킷>/private/${cognito-identity.amazonaws.com:sub}/*`, 신뢰 조건 `cognito-identity.amazonaws.com:aud` = 풀 ID, `amr` = `authenticated`.
- Lambda(Node.js 20, 인라인): 받은 accessToken으로 `GET https://openapi.naver.com/v1/nid/me` (Bearer) → `response.id`로 `GetOpenIdTokenForDeveloperIdentity({IdentityPoolId, Logins: {'login.mydiction.naver': id}})` → `{identityId, token}`. 실패면 401. 역할 권한은 그 API 하나. Function URL `AuthType: NONE`.
- Outputs: `IdentityPoolId`, `BucketName`, `NaverAuthFunctionUrl`.

`docs/account-setup.md`: ① AWS 계정·템플릿 올리기(서울 리전) ② 카카오(앱 만들기, 네이티브 앱 키, 안드로이드 플랫폼·키 해시, 카카오 로그인·OpenID Connect 켜기, 동의 항목 닉네임·프로필 사진) ③ 네이버(애플리케이션 등록, 안드로이드 패키지 `kr.tg.announcer_app`, Client ID·Secret) ④ 구글(OAuth 동의 화면, 웹 클라이언트 ID=serverClientId, 안드로이드 클라이언트 SHA-1) ⑤ 값을 `config/keys.json`에 넣고 `flutter build apk --release --dart-define-from-file=config/keys.json` ⑥ 개인정보처리방침 주소 `https://webpgmlee.github.io/announcer_app/privacy.html`을 각 콘솔에 등록.

- [ ] **Step 1: 키 없이 빌드되는지 확인** — Run: `flutter build apk --release` (keys.json 없음) / Expected: 성공. 앱 실행 시 버튼 "준비 중"(Task 5 테스트로 확인됨).
- [ ] **Step 2: 예시 키로 빌드되는지 확인** — `config/keys.json`에 가짜 값(`kakaoNativeAppKey: "0000"` 등)을 넣고 Run: `flutter build apk --release --dart-define-from-file=config/keys.json` / Expected: 성공, `git status`에 keys.json 없음. 확인 뒤 파일 삭제.
- [ ] **Step 3: 웹 방침 페이지** — `privacy.html`은 `privacyPolicySections`와 같은 글(다운로드 페이지와 같은 스타일). Run: `flutter test && dart run tool/check_release.dart` / Expected: PASS.
- [ ] **Step 4: Commit** — `git commit -m "feat: account backup setup (android keys, aws template, guide, privacy page)"`

AWS 템플릿과 실제 로그인은 사용자가 계정·키를 만든 뒤 폰에서 확인한다 (이 계획 범위에서 실행 확인 불가 — 완료 보고에 명시).
