import 'package:flutter_naver_login/flutter_naver_login.dart';
import 'package:flutter_naver_login/interface/types/naver_login_status.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';

import 'account_config.dart';
import 'cognito.dart';
import 's3_backup_store.dart';

/// 로그인 한 번의 결과: Cognito에 보여 줄 증명과 화면에 보여 줄 이름·사진(백업에는 넣지 않음).
class SignInResult {
  const SignInResult({required this.login, this.displayName, this.photoUrl});
  final IdentityLogin login;
  final String? displayName;
  final String? photoUrl;
}

/// 사용자가 로그인 창을 닫았을 때.
class SignInCancelled implements Exception {
  const SignInCancelled();
}

/// 로그인 방식 하나 (카카오·네이버·구글).
abstract class ProviderSignIn {
  AuthProvider get provider;

  /// 로그인 창을 띄운다. 취소하면 [SignInCancelled].
  Future<SignInResult> signIn();

  /// 앱을 다시 켰을 때 창 없이 다시 로그인한다. 안 되면 null.
  Future<SignInResult?> restore();

  Future<void> signOut();
}

// 아래 세 구현은 각 회사 SDK를 얇게 감싼다. 실제 동작은 키를 넣고 폰에서 확인한다.

class GoogleProviderSignIn implements ProviderSignIn {
  GoogleProviderSignIn(this._config);
  final AccountConfig _config;
  bool _ready = false;

  @override
  AuthProvider get provider => AuthProvider.google;

  Future<void> _init() async {
    if (_ready) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: _config.googleServerClientId,
    );
    _ready = true;
  }

  SignInResult _result(GoogleSignInAccount a) {
    final token = a.authentication.idToken;
    if (token == null) throw Exception('구글 ID 토큰이 없어요');
    return SignInResult(
      login: OidcLogin(issuer: 'accounts.google.com', idToken: token),
      displayName: a.displayName,
      photoUrl: a.photoUrl,
    );
  }

  @override
  Future<SignInResult> signIn() async {
    await _init();
    try {
      return _result(await GoogleSignIn.instance.authenticate());
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled)
        throw const SignInCancelled();
      rethrow;
    }
  }

  @override
  Future<SignInResult?> restore() async {
    await _init();
    final a = await GoogleSignIn.instance.attemptLightweightAuthentication();
    return a == null ? null : _result(a);
  }

  @override
  Future<void> signOut() async {
    await _init();
    await GoogleSignIn.instance.signOut();
  }
}

class KakaoProviderSignIn implements ProviderSignIn {
  @override
  AuthProvider get provider => AuthProvider.kakao;

  Future<SignInResult> _result(OAuthToken token) async {
    final idToken = token.idToken;
    if (idToken == null)
      throw Exception('카카오 ID 토큰이 없어요 (OpenID Connect를 켜 주세요)');
    final me = await UserApi.instance.me();
    return SignInResult(
      login: OidcLogin(issuer: 'kauth.kakao.com', idToken: idToken),
      displayName: me.kakaoAccount?.profile?.nickname,
      photoUrl: me.kakaoAccount?.profile?.profileImageUrl,
    );
  }

  @override
  Future<SignInResult> signIn() async {
    try {
      final token = await isKakaoTalkInstalled()
          ? await UserApi.instance.loginWithKakaoTalk()
          : await UserApi.instance.loginWithKakaoAccount();
      return await _result(token);
    } on KakaoClientException catch (e) {
      if (e.reason == ClientErrorCause.cancelled) throw const SignInCancelled();
      rethrow;
    }
  }

  @override
  Future<SignInResult?> restore() async {
    if (!await AuthApi.instance.hasToken()) return null;
    try {
      // ID 토큰은 금방 만료되므로 새로 받는다.
      return await _result(await AuthApi.instance.refreshToken());
    } on KakaoAuthException {
      // 리프레시 토큰이 만료·취소됨: 다시 로그인해야 한다. 네트워크 오류는 그대로 던져 로그인 상태를 지킨다.
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await UserApi.instance.logout();
    } on Exception {
      // 이미 토큰이 없으면 그대로 로그아웃된 것으로 본다.
    }
  }
}

class NaverProviderSignIn implements ProviderSignIn {
  NaverProviderSignIn(this._config);
  final AccountConfig _config;

  @override
  AuthProvider get provider => AuthProvider.naver;

  Future<SignInResult> _result(
    String accessToken, {
    String? name,
    String? photo,
  }) async {
    final login = await NaverAuthFunction(
      http.Client(),
      _config,
    ).exchange(accessToken);
    return SignInResult(login: login, displayName: name, photoUrl: photo);
  }

  @override
  Future<SignInResult> signIn() async {
    final r = await FlutterNaverLogin.logIn();
    if (r.status != NaverLoginStatus.loggedIn) {
      if (r.status == NaverLoginStatus.loggedOut) throw const SignInCancelled();
      throw Exception(r.errorMessage ?? '네이버 로그인 실패');
    }
    final token =
        r.accessToken?.accessToken ??
        (await FlutterNaverLogin.getCurrentAccessToken()).accessToken;
    return _result(
      token,
      name: r.account?.nickname ?? r.account?.name,
      photo: r.account?.profileImage,
    );
  }

  @override
  Future<SignInResult?> restore() async {
    if (!await FlutterNaverLogin.isLoggedIn()) return null;
    try {
      final token =
          await FlutterNaverLogin.refreshAccessTokenWithRefreshToken();
      final account = await FlutterNaverLogin.getCurrentAccount();
      return await _result(
        token.accessToken,
        name: account.nickname ?? account.name,
        photo: account.profileImage,
      );
    } on BackupException catch (e) {
      // 네이버가 토큰을 거절(401)했으면 다시 로그인해야 한다. 연결 오류는 그대로 던져 로그인 상태를 지킨다.
      if (e.message.contains('(401)')) return null;
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await FlutterNaverLogin.logOut();
  }
}
