// Penny Unified Billing & TestFlight Waitlist Server (Node.js 22, Zero-DB Cloud Run Ready)
// Unified static web + TestFlight waitlist + Stripe checkout licensing server.

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  generateLicenseKey,
  inferPlanTier,
  normalizeStripeAmount,
  verifyStripeSignature,
} from './stripe-webhook.mjs';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const WEB_DIR = path.resolve(__dirname, '../../apps/web');
const PORT = Number(process.env.PORT) || 8080;
const ALLOWED_ORIGIN = process.env.ALLOWED_ORIGIN || 'https://askpenny.bot';

const rateBuckets = new Map();
function checkRateLimit(req, maxPerMin = 12) {
  const ip = String(req.headers['x-forwarded-for'] || req.socket?.remoteAddress || 'unknown')
    .split(',')[0]
    .trim();
  const now = Date.now();
  const cur = rateBuckets.get(ip) || { count: 0, resetAt: now + 60_000 };
  if (now > cur.resetAt) {
    cur.count = 0;
    cur.resetAt = now + 60_000;
  }
  cur.count += 1;
  rateBuckets.set(ip, cur);
  return cur.count <= maxPerMin;
}

function readRawBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    req.on('data', (c) => {
      size += c.length;
      if (size > 2 * 1024 * 1024) {
        reject(new Error('Payload too large'));
        return;
      }
      chunks.push(c);
    });
    req.on('end', () => resolve(Buffer.concat(chunks).toString('utf8')));
    req.on('error', reject);
  });
}

function sendJson(res, status, payload, cors = false) {
  const headers = {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
  };
  if (cors) {
    headers['Access-Control-Allow-Origin'] = ALLOWED_ORIGIN;
    headers['Access-Control-Allow-Methods'] = 'GET, POST, OPTIONS';
    headers['Access-Control-Allow-Headers'] = 'Content-Type';
  }
  res.writeHead(status, headers);
  res.end(JSON.stringify(payload));
}

// Upserts TestFlight Beta applicant directly into Stripe Customers (zero external DB needed)
async function upsertStripeTestflightCustomer(email, planInterest) {
  const stripeKey = process.env.STRIPE_SECRET_KEY;
  if (!stripeKey) return null;

  const searchResp = await fetch(
    `https://api.stripe.com/v1/customers?email=${encodeURIComponent(email)}&limit=1`,
    { headers: { Authorization: `Bearer ${stripeKey}` } }
  );
  const existing = searchResp.ok ? (await searchResp.json())?.data?.[0] : null;
  if (existing?.id) return existing.id;

  const form = new URLSearchParams({
    email,
    description: 'Penny iOS TestFlight Beta Waitlist',
    'metadata[app]': 'penny_ios',
    'metadata[waitlist]': 'testflight_beta',
    'metadata[plan_interest]': planInterest,
  });
  const createResp = await fetch('https://api.stripe.com/v1/customers', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${stripeKey}`,
      'Content-Type': 'application/x-www-form-urlencoded',
    },
    body: form.toString(),
  });
  const created = createResp.ok ? await createResp.json() : null;
  return created?.id || null;
}

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
  '.mp4': 'video/mp4',
  '.webm': 'video/webm',
  '.zip': 'application/zip',
};

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url || '/', 'http://127.0.0.1');
  const method = (req.method || 'GET').toUpperCase();

  try {
    if (url.pathname === '/api/public/testflight-signup') {
      if (method === 'OPTIONS') {
        sendJson(res, 204, {}, true);
        return;
      }
      if (method !== 'POST') {
        sendJson(res, 405, { error: 'Method not allowed' }, true);
        return;
      }
      if (!checkRateLimit(req)) {
        sendJson(res, 429, { error: 'Too many requests. Please wait a minute.' }, true);
        return;
      }
      const body = JSON.parse((await readRawBody(req)) || '{}');
      const email = String(body.email || '').trim().toLowerCase();
      const planInterest = String(body.planInterest || 'testflight_beta').slice(0, 48);
      if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
        sendJson(res, 400, { error: 'Valid Apple ID email is required.' }, true);
        return;
      }
      const stripeCustomerId = await upsertStripeTestflightCustomer(email, planInterest);
      sendJson(
        res,
        200,
        {
          ok: true,
          email,
          status: 'testflight_queued',
          stripeCustomerId,
        },
        true
      );
      return;
    }

    if (url.pathname === '/api/session-license' && method === 'GET') {
      const sessionId = url.searchParams.get('session_id');
      const stripeKey = process.env.STRIPE_SECRET_KEY;
      if (!sessionId || !stripeKey) {
        sendJson(res, 400, { error: 'session_id and STRIPE_SECRET_KEY required' }, true);
        return;
      }
      const resp = await fetch(
        `https://api.stripe.com/v1/checkout/sessions/${encodeURIComponent(sessionId)}?expand[]=line_items`,
        { headers: { Authorization: `Bearer ${stripeKey}` } }
      );
      if (!resp.ok) {
        sendJson(res, resp.status, { error: 'Unable to retrieve checkout session' }, true);
        return;
      }
      const session = await resp.json();
      const paid = session.payment_status === 'paid';
      const email = (session.customer_details?.email || session.customer_email || '').toLowerCase().trim();
      sendJson(
        res,
        200,
        {
          paid,
          email,
          plan: inferPlanTier(session),
          amount: normalizeStripeAmount(session.amount_total ?? 0, session.currency),
          licenseKey: paid && email ? generateLicenseKey(email) : null,
        },
        true
      );
      return;
    }

    if (url.pathname === '/api/stripe-webhook' && method === 'POST') {
      const raw = await readRawBody(req);
      const sig = req.headers['stripe-signature'];
      const secret = process.env.STRIPE_WEBHOOK_SECRET;
      if (!verifyStripeSignature(raw, sig, secret)) {
        sendJson(res, 400, { error: 'Invalid Stripe webhook signature' });
        return;
      }
      const event = JSON.parse(raw);
      if (event.type === 'checkout.session.completed') {
        const session = event.data?.object || {};
        const email = (session.customer_details?.email || session.customer_email || '').toLowerCase().trim();
        const key = email ? generateLicenseKey(email) : null;
        if (email && key && process.env.RESEND_API_KEY) {
          const from = process.env.FROM_EMAIL || 'Penny <beta@askpenny.bot>';
          await fetch('https://api.resend.com/emails', {
            method: 'POST',
            headers: {
              Authorization: `Bearer ${process.env.RESEND_API_KEY}`,
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({
              from,
              to: [email],
              subject: 'Your Penny Pro License Key & iOS TestFlight Invite',
              text: `Welcome to Penny!\n\nYour Penny Pro License Key: ${key}\n\nYour Apple ID (${email}) has been prioritized for the next iOS TestFlight beta wave.\n\nPreview anytime: https://askpenny.bot/app.html`,
            }),
          });
        }
      }
      sendJson(res, 200, { received: true });
      return;
    }

    // Serve static web app
    const relPath = url.pathname === '/' ? 'index.html' : url.pathname.replace(/^\/+/, '');
    const resolved = path.resolve(WEB_DIR, relPath);
    if (!resolved.startsWith(WEB_DIR) || !fs.existsSync(resolved) || fs.statSync(resolved).isDirectory()) {
      sendJson(res, 404, { error: 'Not found' });
      return;
    }
    const ext = path.extname(resolved).toLowerCase();
    const stat = fs.statSync(resolved);
    res.writeHead(200, {
      'Content-Type': MIME_TYPES[ext] || 'application/octet-stream',
      'Content-Length': String(stat.size),
    });
    fs.createReadStream(resolved).pipe(res);
  } catch (err) {
    sendJson(res, 400, { error: err instanceof Error ? err.message : 'Bad request' }, true);
  }
});

server.listen(PORT, () => {
  console.log(`[penny-billing] Listening on :${PORT}`);
});
