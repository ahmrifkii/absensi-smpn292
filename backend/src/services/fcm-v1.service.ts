import { createSign } from 'crypto';
import { env } from '../config/env';

interface FirebaseServiceAccount {
  projectId: string;
  clientEmail: string;
  privateKey: string;
}

export interface FcmV1MessageInput {
  title: string;
  body: string;
  url?: string;
  tag?: string;
  referensiTipe?: string;
  referensiId?: number;
}

export interface FcmV1SendResult {
  ok: boolean;
  unregistered?: boolean;
  error?: string;
}

let cachedCreds: FirebaseServiceAccount | null | undefined;
let cachedAccessToken: { token: string; expiresAtMs: number } | null = null;

function base64UrlEncode(input: string | Buffer): string {
  return Buffer.from(input)
    .toString('base64')
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/g, '');
}

function getServiceAccount(): FirebaseServiceAccount | null {
  if (cachedCreds !== undefined) return cachedCreds;

  // 1. Prioritas: FIREBASE_SERVICE_ACCOUNT_JSON (raw JSON atau Base64 JSON)
  if (env.firebaseServiceAccountJson) {
    try {
      const raw = env.firebaseServiceAccountJson.trim();
      const jsonStr = raw.startsWith('{')
        ? raw
        : Buffer.from(raw, 'base64').toString('utf8');
      const parsed = JSON.parse(jsonStr) as {
        project_id?: string;
        client_email?: string;
        private_key?: string;
      };
      if (parsed.project_id && parsed.client_email && parsed.private_key) {
        cachedCreds = {
          projectId: parsed.project_id.trim(),
          clientEmail: parsed.client_email.trim(),
          privateKey: parsed.private_key.replace(/\\n/g, '\n').trim(),
        };
        return cachedCreds;
      }
    } catch {
      // Fallback ke variabel terpisah bila JSON tidak valid
    }
  }

  // 2. Fallback: variabel terpisah
  if (env.firebaseProjectId && env.firebaseClientEmail && env.firebasePrivateKey) {
    cachedCreds = {
      projectId: env.firebaseProjectId,
      clientEmail: env.firebaseClientEmail,
      privateKey: env.firebasePrivateKey,
    };
    return cachedCreds;
  }

  cachedCreds = null;
  return null;
}

export function isFcmV1Configured(): boolean {
  return Boolean(getServiceAccount());
}

async function getOAuthAccessToken(creds: FirebaseServiceAccount): Promise<string> {
  const nowMs = Date.now();
  if (cachedAccessToken && cachedAccessToken.expiresAtMs > nowMs + 60_000) {
    return cachedAccessToken.token;
  }

  const nowSec = Math.floor(nowMs / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claim = base64UrlEncode(
    JSON.stringify({
      iss: creds.clientEmail,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: nowSec,
      exp: nowSec + 3600,
    })
  );
  const signingInput = `${header}.${claim}`;
  const signer = createSign('RSA-SHA256');
  signer.update(signingInput);
  signer.end();
  const signature = base64UrlEncode(signer.sign(creds.privateKey));
  const assertion = `${signingInput}.${signature}`;

  const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }).toString(),
    signal: AbortSignal.timeout(8000),
  });

  if (!tokenRes.ok) {
    const errText = await tokenRes.text().catch(() => '');
    throw new Error(`FCM OAuth error ${tokenRes.status}: ${errText.slice(0, 200)}`);
  }

  const json = (await tokenRes.json()) as { access_token?: string; expires_in?: number };
  if (!json.access_token) {
    throw new Error('FCM OAuth response missing access_token');
  }

  // Cache 50 menit (default Google OAuth berlaku 60 menit)
  const ttlSec = Math.min(json.expires_in ?? 3600, 3000);
  cachedAccessToken = {
    token: json.access_token,
    expiresAtMs: nowMs + ttlSec * 1000,
  };
  return json.access_token;
}

function extractTabFromUrl(url?: string): string {
  if (!url) return '';
  const qIdx = url.indexOf('?');
  if (qIdx < 0) return '';
  const params = new URLSearchParams(url.slice(qIdx + 1));
  return params.get('tab') || '';
}

export async function sendFcmV1Message(
  token: string,
  input: FcmV1MessageInput
): Promise<FcmV1SendResult> {
  const creds = getServiceAccount();
  if (!creds) {
    return { ok: false, error: 'FCM_NOT_CONFIGURED' };
  }

  try {
    const accessToken = await getOAuthAccessToken(creds);
    const tab = extractTabFromUrl(input.url);
    const data: Record<string, string> = {
      title: input.title,
      body: input.body,
      url: input.url || '/#/wali',
      tag: input.tag || 'myabsensi-notif',
      click_action: 'FLUTTER_NOTIFICATION_CLICK',
    };
    if (tab) data.tab = tab;
    if (input.referensiTipe) data.referensiTipe = input.referensiTipe;
    if (input.referensiId !== undefined && input.referensiId !== null) {
      data.referensiId = String(input.referensiId);
    }

    const endpoint = `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(
      creds.projectId
    )}/messages:send`;

    const res = await fetch(endpoint, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${accessToken}`,
      },
      body: JSON.stringify({
        message: {
          token,
          notification: {
            title: input.title,
            body: input.body,
          },
          data,
          android: {
            priority: 'HIGH',
            ttl: '3600s',
            notification: {
              channel_id: 'myabsensi_urgent',
              sound: 'default',
              default_vibrate_timings: true,
              notification_priority: 'PRIORITY_MAX',
              visibility: 'PUBLIC',
              tag: input.tag || 'myabsensi-notif',
              click_action: 'FLUTTER_NOTIFICATION_CLICK',
            },
          },
        },
      }),
      signal: AbortSignal.timeout(8000),
    });

    if (res.ok) {
      return { ok: true };
    }

    const rawErr = await res.text().catch(() => '');
    const upper = rawErr.toUpperCase();
    const isUnregistered =
      res.status === 404 ||
      upper.includes('UNREGISTERED') ||
      (upper.includes('INVALID_ARGUMENT') && upper.includes('REGISTRATION TOKEN'));

    return {
      ok: false,
      unregistered: isUnregistered,
      error: `FCM HTTP ${res.status}: ${rawErr.slice(0, 200)}`,
    };
  } catch (err: unknown) {
    return {
      ok: false,
      error: err instanceof Error ? err.message : 'FCM_SEND_ERROR',
    };
  }
}
