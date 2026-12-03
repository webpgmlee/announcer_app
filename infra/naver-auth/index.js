// 네이버 로그인 확인 Lambda (Node.js 20). infra/account-backup.yaml에 같은 코드가 인라인으로 들어 있다.
// 앱이 보낸 네이버 액세스 토큰으로 네이버 프로필 API를 불러 사용자 ID를 확인하고,
// Cognito 개발자 인증 ID와 토큰을 돌려준다. 토큰이 틀리면 401.
const {
  CognitoIdentityClient,
  GetOpenIdTokenForDeveloperIdentityCommand,
} = require('@aws-sdk/client-cognito-identity');

const cognito = new CognitoIdentityClient({});

exports.handler = async (event) => {
  const reply = (status, body) => ({
    statusCode: status,
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  try {
    const raw = event.isBase64Encoded ? Buffer.from(event.body || '', 'base64').toString() : event.body;
    const accessToken = JSON.parse(raw || '{}').accessToken;
    if (!accessToken) return reply(400, { error: 'accessToken required' });

    const me = await fetch('https://openapi.naver.com/v1/nid/me', {
      headers: { Authorization: `Bearer ${accessToken}` },
    });
    if (!me.ok) return reply(401, { error: 'invalid naver token' });
    const profile = await me.json();
    const naverId = profile && profile.response && profile.response.id;
    if (!naverId) return reply(401, { error: 'invalid naver token' });

    const out = await cognito.send(
      new GetOpenIdTokenForDeveloperIdentityCommand({
        IdentityPoolId: process.env.IDENTITY_POOL_ID,
        Logins: { [process.env.DEVELOPER_PROVIDER]: naverId },
      }),
    );
    return reply(200, { identityId: out.IdentityId, token: out.Token });
  } catch (e) {
    console.error(e);
    return reply(500, { error: 'server error' });
  }
};
