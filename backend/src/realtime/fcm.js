const admin = require('firebase-admin');
const path = require('path');
const fs = require('fs');

let initialized = false;
// Map<userKey, Set<fcmToken>>
const userTokenStore = new Map();

function normalizeKey(code) {
  return String(code || '').trim();
}

function registerFcmToken(userCodes, token) {
  const cleanToken = String(token || '').trim();
  if (!cleanToken) return;

  const list = Array.isArray(userCodes) ? userCodes : [userCodes];
  for (const code of list) {
    const key = normalizeKey(code);
    if (!key) continue;
    if (!userTokenStore.has(key)) {
      userTokenStore.set(key, new Set());
    }
    userTokenStore.get(key).add(cleanToken);
  }
}

function getTokensForUsers(userCodes) {
  const list = Array.isArray(userCodes) ? userCodes : [userCodes];
  const result = new Set();

  for (const code of list) {
    const key = normalizeKey(code);
    const set = userTokenStore.get(key);
    if (set) {
      for (const t of set) result.add(t);
    }
  }
  return Array.from(result);
}

function ensureFirebaseAdmin() {
  if (initialized) return true;
  if (admin.apps.length > 0) {
    initialized = true;
    return true;
  }

  const keyPath =
    process.env.GOOGLE_APPLICATION_CREDENTIALS ||
    path.join(__dirname, '../../config/serviceAccountKey.json');

  if (!fs.existsSync(keyPath)) {
    return false;
  }

  const serviceAccount = require(keyPath);
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });
  initialized = true;
  return true;
}

async function sendPushToUsers(userCodes, { title, body, data = {} }) {
  const tokens = getTokensForUsers(userCodes);
  if (tokens.length === 0) return;
  if (!ensureFirebaseAdmin()) return;

  const stringData = {};
  for (const [k, v] of Object.entries(data)) {
    stringData[k] = v == null ? '' : String(v);
  }

  try {
    await admin.messaging().sendEachForMulticast({
      tokens,
      notification: { title, body },
      data: stringData,
      android: {
        priority: 'high',
        notification: {
          channelId: 'ke_hoach_nhac_hen_channel',
          sound: 'default',
        },
      },
    });
  } catch (err) {
    console.error('[FCM] Lỗi gửi push notification:', err.message);
  }
}

module.exports = {
  registerFcmToken,
  getTokensForUsers,
  sendPushToUsers,
};