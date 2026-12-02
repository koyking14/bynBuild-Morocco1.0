'use strict';

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const Parser = require('rss-parser');
const admin = require('firebase-admin');

const app = express();
const parser = new Parser({ timeout: 10000, headers: { 'User-Agent': 'MoroccoPlus/1.0 (+official national teams app)' } });
const PORT = Number(process.env.PORT || 8080);
const API_BASE = (process.env.API_FOOTBALL_BASE_URL || 'https://v3.football.api-sports.io').replace(/\/+$/, '');
const API_KEY = process.env.API_FOOTBALL_KEY || '';
const requestedPollSeconds = Number(process.env.LIVE_POLL_SECONDS || 60);
const POLL_SECONDS = Number.isFinite(requestedPollSeconds) ? Math.max(15, Math.floor(requestedPollSeconds)) : 60;
const LIVE_POLL_MS = POLL_SECONDS * 1000;
const OFFICIAL_HOSTS = ['frmf.ma', 'cafonline.com', 'fifa.com'];

let db = null;
let messaging = null;
let liveFixturesCache = [];
let liveFixturesUpdatedAt = null;
let adminReady = false;
if (process.env.FIREBASE_SERVICE_ACCOUNT_JSON) {
  try {
    const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT_JSON);
    admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
    db = admin.firestore();
    messaging = admin.messaging();
    adminReady = true;
  } catch (error) {
    console.error('Firebase Admin initialization failed:', error.message);
  }
} else if (process.env.GOOGLE_APPLICATION_CREDENTIALS || process.env.K_SERVICE) {
  try {
    admin.initializeApp({ credential: admin.credential.applicationDefault() });
    db = admin.firestore();
    messaging = admin.messaging();
    adminReady = true;
  } catch (error) {
    console.error('Firebase ADC initialization failed:', error.message);
  }
}

app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
app.use(cors({ origin: true, methods: ['GET', 'POST'], allowedHeaders: ['Content-Type'] }));
app.use(express.json({ limit: '64kb' }));
app.use('/v1', rateLimit({ windowMs: 60 * 1000, limit: 120, standardHeaders: 'draft-8', legacyHeaders: false }));

function readTeams() {
  try {
    const rows = JSON.parse(process.env.MOROCCO_TEAMS_JSON || '[]');
    if (!Array.isArray(rows)) return [];
    return rows.filter((row) => Number.isInteger(Number(row.id)) && Number(row.id) > 0 &&
      typeof row.code === 'string' && typeof (row.categoryCode || row.category_code) === 'string')
      .map((row) => ({
        id: Number(row.id),
        code: String(row.code),
        categoryCode: String(row.categoryCode || row.category_code),
        name: String(row.name || 'منتخب المغرب'),
        logo: typeof row.logo === 'string' ? row.logo : '',
        coach: typeof row.coach === 'string' ? row.coach : '',
        country: 'المغرب',
      }));
  } catch (_) {
    return [];
  }
}

function categoryForTeam(teamId) {
  return readTeams().find((team) => team.id === Number(teamId))?.categoryCode || '';
}

function mapFixture(row) {
  const homeId = row?.teams?.home?.id;
  const awayId = row?.teams?.away?.id;
  const teamId = readTeams().find((team) => team.id === Number(homeId))?.id ||
    readTeams().find((team) => team.id === Number(awayId))?.id;
  return {
    ...row,
    categoryCode: categoryForTeam(teamId),
    source: 'API-Football',
  };
}

const responseCache = new Map();
function cacheGet(key) {
  const item = responseCache.get(key);
  if (!item || item.expiresAt < Date.now()) return null;
  return item.value;
}
function cacheSet(key, value, ttlMs) {
  responseCache.set(key, { value, expiresAt: Date.now() + ttlMs });
}

async function football(path, params = {}) {
  if (!API_KEY) throw new Error('API_FOOTBALL_KEY is not configured');
  const url = new URL(`${API_BASE}${path}`);
  for (const [key, value] of Object.entries(params)) {
    if (value !== undefined && value !== null && `${value}` !== '') url.searchParams.set(key, `${value}`);
  }
  const response = await fetch(url, {
    headers: { 'x-apisports-key': API_KEY, 'Accept': 'application/json' },
    signal: AbortSignal.timeout(15000),
  });
  if (!response.ok) throw new Error(`API-Football returned HTTP ${response.status}`);
  const body = await response.json();
  if (body.errors && Object.keys(body.errors).length) throw new Error(JSON.stringify(body.errors));
  return Array.isArray(body.response) ? body.response : [];
}

function dateString(value) {
  if (typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value)) return value;
  return new Date().toISOString().slice(0, 10);
}

function isConfiguredMoroccoFixture(row) {
  const ids = new Set(readTeams().map((team) => team.id));
  return ids.has(Number(row?.teams?.home?.id)) || ids.has(Number(row?.teams?.away?.id));
}

async function fetchMatches({ date, live }) {
  const teams = readTeams();
  if (!API_KEY) return [];
  if (live) {
    if (liveFixturesUpdatedAt && Date.now() - liveFixturesUpdatedAt < LIVE_POLL_MS * 2) {
      return liveFixturesCache;
    }
    const rows = await football('/fixtures', { live: 'all' });
    liveFixturesCache = rows.filter(isConfiguredMoroccoFixture).map(mapFixture);
    liveFixturesUpdatedAt = Date.now();
    return liveFixturesCache;
  }
  const day = dateString(date);
  const cacheKey = `date:${day}`;
  const cached = cacheGet(cacheKey);
  if (cached) return cached;
  // One date query is cheaper than one request per team; exact ID filtering still excludes clubs.
  const rows = await football('/fixtures', { date: day });
  const deduped = rows.filter(isConfiguredMoroccoFixture).map(mapFixture)
    .sort((a, b) => new Date(a.fixture?.date || 0) - new Date(b.fixture?.date || 0));
  cacheSet(cacheKey, deduped, 5 * 60 * 1000);
  return deduped;
}

function officialFeedUrl(value) {
  try {
    const url = new URL(value);
    const host = url.hostname.toLowerCase();
    return (url.protocol === 'https:') && OFFICIAL_HOSTS.some((allowed) => host === allowed || host.endsWith(`.${allowed}`));
  } catch (_) {
    return false;
  }
}

function mapNewsItem(item, feedTitle) {
  const url = item.link || item.guid || '';
  let image = item.enclosure?.url || '';
  if (!image && Array.isArray(item.enclosures)) image = item.enclosures.find((entry) => entry.url)?.url || '';
  if (!image && item['media:content']?.$.url) image = item['media:content'].$.url;
  const published = item.isoDate || item.pubDate || '';
  return {
    title: String(item.title || 'خبر رسمي'),
    url: String(url),
    summary: String(item.contentSnippet || item.summary || '').replace(/<[^>]*>/g, '').slice(0, 480),
    image: String(image),
    publishedAt: published ? new Date(published).toISOString() : '',
    source: feedTitle,
  };
}

async function getOfficialNews() {
  const feeds = (process.env.OFFICIAL_NEWS_FEEDS || '').split(',').map((x) => x.trim()).filter(Boolean);
  const permitted = feeds.filter(officialFeedUrl);
  const items = [];
  for (const url of permitted) {
    try {
      const feed = await parser.parseURL(url);
      for (const entry of (feed.items || []).slice(0, 20)) {
        const mapped = mapNewsItem(entry, feed.title || new URL(url).hostname);
        if (mapped.url && officialFeedUrl(mapped.url)) items.push(mapped);
      }
    } catch (_) {
      // A failed official feed is skipped; no unverified substitute is used.
    }
  }
  return items.sort((a, b) => new Date(b.publishedAt || 0) - new Date(a.publishedAt || 0)).slice(0, 60);
}

function safeDeviceId(value) {
  return typeof value === 'string' && /^[a-zA-Z0-9_-]{8,100}$/.test(value) ? value : null;
}

app.get('/health', (_req, res) => res.json({
  ok: true,
  providerConfigured: Boolean(API_KEY),
  pushConfigured: adminReady,
  mappedTeams: readTeams().length,
  livePollSeconds: POLL_SECONDS,
}));

app.get('/v1/categories', (_req, res) => {
  const known = [
    ['senior_men', 'المنتخب الأول رجال'], ['senior_women', 'المنتخب الأول سيدات'], ['u23', 'المنتخب الأولمبي U23'],
    ['u20_men', 'منتخب U20 رجال'], ['u20_women', 'منتخب U20 سيدات'], ['u17_men', 'منتخب U17 رجال'],
    ['u17_women', 'منتخب U17 سيدات'], ['u15', 'منتخب U15'], ['futsal_men', 'الفوتسال رجال'],
    ['futsal_women', 'الفوتسال سيدات'], ['beach_men', 'الكرة الشاطئية رجال'], ['beach_women', 'الكرة الشاطئية سيدات'],
  ].map(([code, name]) => ({ code, name }));
  const extra = [...new Set(readTeams().map((team) => team.categoryCode))]
    .filter((code) => !known.some((item) => item.code === code)).map((code) => ({ code, name: code }));
  res.json({ items: [...known, ...extra] });
});

app.get('/v1/teams', (_req, res) => res.json({ items: readTeams() }));

app.get('/v1/teams/:id', async (req, res) => {
  try {
    const id = Number(req.params.id);
    const team = readTeams().find((item) => item.id === id);
    if (!team) return res.status(404).json({ error: 'المنتخب غير موجود ضمن إعدادات المصدر.' });
    const [squads, coaches, recentMatches] = await Promise.all([
      football('/players/squads', { team: id }).catch(() => []),
      football('/coachs', { team: id }).catch(() => []),
      football('/fixtures', { team: id, last: 5 }).catch(() => []),
    ]);
    const coach = coaches[0]?.name || coaches[0]?.coach?.name || team.coach || '';
    res.json({
      team, coach,
      players: squads[0]?.players || [],
      recentMatches: recentMatches.filter(isConfiguredMoroccoFixture).map(mapFixture),
      source: 'API-Football',
    });
  } catch (error) {
    res.status(502).json({ error: `تعذر تحميل ملف المنتخب: ${error.message}` });
  }
});

app.get('/v1/matches', async (req, res) => {
  try {
    const live = req.query.live === 'true';
    let rows = await fetchMatches({ date: req.query.date, live });
    if (req.query.category) rows = rows.filter((row) => row.categoryCode === req.query.category);
    res.json({ items: rows, source: 'API-Football', refreshedAt: new Date().toISOString() });
  } catch (error) {
    res.status(502).json({ error: `مصدر المباريات غير متاح: ${error.message}` });
  }
});

app.get('/v1/matches/:id', async (req, res) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) return res.status(400).json({ error: 'معرّف المباراة غير صالح.' });
    const cached = cacheGet(`detail:${id}`);
    if (cached) return res.json({ item: cached });
    const [fixtures, events, lineups, statistics] = await Promise.all([
      football('/fixtures', { id }),
      football('/fixtures/events', { fixture: id }),
      football('/fixtures/lineups', { fixture: id }),
      football('/fixtures/statistics', { fixture: id }),
    ]);
    if (!fixtures.length || !isConfiguredMoroccoFixture(fixtures[0])) return res.status(404).json({ error: 'المباراة غير موجودة ضمن مباريات المنتخبات المغربية المهيأة.' });
    const base = mapFixture(fixtures[0]);
    const homeId = base.teams?.home?.id;
    const awayId = base.teams?.away?.id;
    const h2hRows = homeId && awayId ? await football('/fixtures/headtohead', { h2h: `${homeId}-${awayId}`, last: 5 }).catch(() => []) : [];
    const h2h = h2hRows.map((row) => ({
      home: row.teams?.home?.name || '', away: row.teams?.away?.name || '',
      score: `${row.goals?.home ?? '—'} - ${row.goals?.away ?? '—'}`, date: row.fixture?.date || '',
    }));
    const item = {
      ...base,
      detail: { events, lineups, statistics, broadcasts: [], weather: '', h2h, highlights: [], commentary: [] },
    };
    cacheSet(`detail:${id}`, item, 15 * 1000);
    res.json({ item });
  } catch (error) {
    res.status(502).json({ error: `تعذر تحميل تفاصيل المباراة: ${error.message}` });
  }
});

app.get('/v1/news', async (_req, res) => {
  try {
    res.json({ items: await getOfficialNews(), sourcePolicy: OFFICIAL_HOSTS });
  } catch (error) {
    res.status(502).json({ error: `تعذر تحميل الأخبار الرسمية: ${error.message}` });
  }
});

app.post('/v1/devices/register', async (req, res) => {
  try {
    if (!db) return res.status(503).json({ error: 'Firebase Admin / Firestore غير مهيأ على الخادم.' });
    const deviceId = safeDeviceId(req.body?.deviceId);
    if (!deviceId) return res.status(400).json({ error: 'معرّف الجهاز غير صالح.' });
    const categories = Array.isArray(req.body.categories) ? req.body.categories.filter((x) => typeof x === 'string').slice(0, 30) : [];
    const eventTypes = Array.isArray(req.body.eventTypes) ? req.body.eventTypes.filter((x) => typeof x === 'string').slice(0, 30) : [];
    const fcmToken = typeof req.body.fcmToken === 'string' ? req.body.fcmToken.slice(0, 4096) : '';
    const reminderMatchIds = Array.isArray(req.body.reminderMatchIds) ? req.body.reminderMatchIds.map(Number).filter((x) => Number.isInteger(x) && x > 0).slice(0, 100) : [];
    await db.collection('devices').doc(deviceId).set({
      deviceId,
      fcmToken,
      oneSignalUserId: deviceId,
      categories,
      eventTypes,
      reminderMatchIds,
      sound: req.body.sound !== false,
      vibration: req.body.vibration !== false,
      enabled: req.body.enabled !== false,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
    res.json({ ok: true });
  } catch (error) {
    res.status(500).json({ error: `تعذر تسجيل الجهاز: ${error.message}` });
  }
});

async function sendOneSignalFallback(deviceId, title, body, data) {
  const appId = process.env.ONESIGNAL_APP_ID;
  const restKey = process.env.ONESIGNAL_REST_API_KEY;
  if (!appId || !restKey) return false;
  const response = await fetch('https://api.onesignal.com/notifications', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Key ${restKey}` },
    body: JSON.stringify({
      app_id: appId,
      include_aliases: { external_id: [deviceId] },
      target_channel: 'push',
      headings: { ar: title, en: title },
      contents: { ar: body, en: body },
      data,
    }),
    signal: AbortSignal.timeout(10000),
  });
  return response.ok;
}

async function sendNotice(notice) {
  if (!db) return;
  const snapshot = await db.collection('devices').where('enabled', '==', true).get();
  const categoryCode = notice.categoryCode || '';
  const eventType = notice.eventType || '';
  const data = Object.fromEntries(Object.entries({
    matchId: notice.matchId ? String(notice.matchId) : '',
    categoryCode,
    eventType,
    title: notice.title,
    body: notice.body,
  }).map(([key, value]) => [key, String(value)]));
  for (const doc of snapshot.docs) {
    const device = doc.data();
    if (categoryCode && !Array.isArray(device.categories)) continue;
    if (categoryCode && !device.categories.includes(categoryCode)) continue;
    if (eventType && (!Array.isArray(device.eventTypes) || !device.eventTypes.includes(eventType))) continue;
    if (eventType.startsWith('reminder_') && (!Array.isArray(device.reminderMatchIds) || !device.reminderMatchIds.includes(Number(notice.matchId)))) continue;
    let sent = false;
    if (messaging && device.fcmToken) {
      try {
        await messaging.send({
          token: device.fcmToken,
          notification: { title: notice.title, body: notice.body },
          data,
          android: {
            priority: 'high',
            notification: {
              channelId: `mp_${device.sound === false ? 0 : 1}_${device.vibration === false ? 0 : 1}`,
              sound: device.sound === false ? undefined : 'default',
              defaultVibrateTimings: device.vibration !== false,
            },
          },
        });
        sent = true;
      } catch (_) {
        sent = false;
      }
    }
    if (!sent) {
      try { await sendOneSignalFallback(device.oneSignalUserId || doc.id, notice.title, notice.body, data); } catch (_) {}
    }
  }
}

function eventType(event) {
  const type = String(event?.type || '').toLowerCase();
  const detail = String(event?.detail || '').toLowerCase();
  if (detail.includes('cancel') || detail.includes('disallow') || (type === 'var' && detail.includes('goal'))) return 'goal_cancelled';
  if (type === 'card' && detail.includes('red')) return 'red_card';
  if (detail.includes('penalty') && type !== 'goal') return 'penalty';
  if (type === 'goal' && detail.includes('penalty')) return 'penalty';
  if (type === 'goal') return 'goal';
  if (detail.includes('penalty')) return 'penalty';
  return '';
}

function eventKey(event) {
  return [event?.time?.elapsed, event?.time?.extra, event?.type, event?.detail, event?.player?.id, event?.player?.name].join('|');
}

async function pollLiveAndNotify() {
  if (!API_KEY || !db || !adminReady) return;
  const teams = readTeams();
  if (!teams.length) return;
  const rows = await football('/fixtures', { live: 'all' });
  liveFixturesCache = rows.filter(isConfiguredMoroccoFixture).map(mapFixture);
  liveFixturesUpdatedAt = Date.now();
  for (const row of liveFixturesCache) {
    const fixtureId = Number(row.fixture?.id);
    if (!fixtureId) continue;
    const docRef = db.collection('fixture_state').doc(String(fixtureId));
    const oldDoc = await docRef.get();
    const old = oldDoc.exists ? oldDoc.data() : null;
    const currentStatus = String(row.fixture?.status?.short || '');
    const currentEvents = await football('/fixtures/events', { fixture: fixtureId }).catch(() => []);
    const keys = currentEvents.map(eventKey);
    if (old) {
      const oldKeys = new Set(old.eventKeys || []);
      const teamCode = categoryForTeam(row.teams?.home?.id) || categoryForTeam(row.teams?.away?.id);
      for (const event of currentEvents) {
        if (oldKeys.has(eventKey(event))) continue;
        const type = eventType(event);
        if (!type) continue;
        const player = event.player?.name || '';
        const minute = event.time?.elapsed ? ` في الدقيقة ${event.time.elapsed}` : '';
        await sendNotice({
          matchId: fixtureId,
          categoryCode: teamCode,
          eventType: type,
          title: type === 'goal' ? 'هدف للمغرب أو منافسه' : type === 'red_card' ? 'بطاقة حمراء' : type === 'penalty' ? 'ضربة جزاء' : 'تم إلغاء هدف',
          body: `${player}${minute}`.trim() || 'تحديث جديد في المباراة',
        });
      }
      if (!old.lineupSent) {
        const lineupRows = await football('/fixtures/lineups', { fixture: fixtureId }).catch(() => []);
        if (lineupRows.length > 0) {
          await sendNotice({ matchId: fixtureId, categoryCode: categoryForTeam(row.teams?.home?.id) || categoryForTeam(row.teams?.away?.id), eventType: 'lineup', title: 'التشكيلة الرسمية', body: 'تم نشر التشكيلة الرسمية للمباراة.' });
          old.lineupSent = true;
        }
      }
      if (old.status !== currentStatus) {
        const notices = {
          '1H': ['match_start', 'انطلاق المباراة', 'بدأت المباراة الآن'],
          'HT': ['half_time', 'نهاية الشوط الأول', 'انتهى الشوط الأول'],
          'FT': ['full_time', 'نهاية المباراة', 'انتهت المباراة'],
        };
        const notice = notices[currentStatus];
        if (notice) await sendNotice({ matchId: fixtureId, categoryCode: categoryForTeam(row.teams?.home?.id) || categoryForTeam(row.teams?.away?.id), eventType: notice[0], title: notice[1], body: notice[2] });
      }
    }
    await docRef.set({ status: currentStatus, eventKeys: keys, lineupSent: old ? Boolean(old.lineupSent) : false, updatedAt: admin.firestore.FieldValue.serverTimestamp() }, { merge: true });
  }
}

const remindersSent = new Set();
async function pollReminders() {
  if (!API_KEY || !db || !adminReady) return;
  const today = new Date();
  for (const offset of [0, 1]) {
    const date = new Date(today.getTime() + offset * 86400000).toISOString().slice(0, 10);
    const rows = await fetchMatches({ date, live: false }).catch(() => []);
    for (const row of rows) {
      const fixtureId = Number(row.fixture?.id);
      const kickoff = Date.parse(row.fixture?.date || '');
      if (!fixtureId || !Number.isFinite(kickoff)) continue;
      for (const [minutes, eventType, title] of [[1440, 'reminder_24h', 'المباراة بعد 24 ساعة'], [60, 'reminder_1h', 'المباراة بعد ساعة'], [15, 'reminder_15m', 'المباراة بعد 15 دقيقة']]) {
        const remaining = kickoff - Date.now();
        const key = `${fixtureId}:${eventType}`;
        if (!remindersSent.has(key) && remaining > 0 && remaining <= minutes * 60000 && remaining > minutes * 60000 - 120000) {
          const reminderRef = db.collection('reminder_state').doc(key);
          try {
            await reminderRef.create({ sentAt: admin.firestore.FieldValue.serverTimestamp() });
            remindersSent.add(key);
            await sendNotice({ matchId: fixtureId, categoryCode: row.categoryCode, eventType, title, body: `${row.teams?.home?.name || ''} ضد ${row.teams?.away?.name || ''}` });
          } catch (_) { remindersSent.add(key); }
        }
      }
    }
  }
}

async function pollOfficialNewsAndNotify() {
  if (!db || !adminReady) return;
  const items = await getOfficialNews();
  const now = Date.now();
  for (const item of items.slice(0, 30)) {
    const publishedAt = Date.parse(item.publishedAt || '');
    if (!item.url || !Number.isFinite(publishedAt) || now - publishedAt > 30 * 60 * 1000 || publishedAt > now + 60000) continue;
    const key = Buffer.from(item.url).toString('base64url').slice(0, 120);
    try {
      await db.collection('news_state').doc(key).create({ url: item.url, createdAt: admin.firestore.FieldValue.serverTimestamp() });
      await sendNotice({ eventType: 'breaking_news', title: 'خبر رسمي جديد', body: item.title.slice(0, 160) });
    } catch (_) {
      // Existing URL means this official story was already announced.
    }
  }
}

app.use((error, _req, res, _next) => {
  res.status(500).json({ error: 'خطأ داخلي غير متوقع.' });
});

app.listen(PORT, () => {
  console.log(`Morocco+ backend listening on ${PORT}`);
  if (API_KEY && db) {
    setInterval(() => pollLiveAndNotify().catch((error) => console.error('Live poll failed:', error.message)), LIVE_POLL_MS);
    setInterval(() => pollReminders().catch((error) => console.error('Reminder poll failed:', error.message)), 60 * 1000);
    setInterval(() => pollOfficialNewsAndNotify().catch((error) => console.error('Official news poll failed:', error.message)), 15 * 60 * 1000);
    pollLiveAndNotify().catch(() => {});
    pollReminders().catch(() => {});
    pollOfficialNewsAndNotify().catch(() => {});
  }
});
