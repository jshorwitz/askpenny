// Penny Billing & TestFlight Waitlist Engine
// Zero-DB Stripe Checkout + Deterministic SHA-256 License Key + TestFlight Customer Waitlist
// Required env vars:
//   STRIPE_SECRET_KEY      (sk_live_... or sk_test_...)
//   STRIPE_WEBHOOK_SECRET  (whsec_...)
//   RESEND_API_KEY         (optional; sends instant license key + TestFlight instructions)
//   FROM_EMAIL             (optional; defaults to "Penny <beta@askpenny.bot>")

import crypto from 'node:crypto';

export const PUBLIC_SALT = 'AskPenny2026Pro';

export const ZERO_DECIMAL_CURRENCIES = new Set([
  'bif', 'clp', 'djf', 'gnf', 'jpy', 'kmf', 'krw', 'mga',
  'pyg', 'rwf', 'ugx', 'vnd', 'vuv', 'xaf', 'xof', 'xpf',
]);

export function normalizeStripeAmount(rawAmount, currency = 'usd') {
  const num = Number(rawAmount ?? 0);
  if (!Number.isFinite(num)) return 0;
  const cur = String(currency || 'usd').toLowerCase();
  return ZERO_DECIMAL_CURRENCIES.has(cur) ? num : Number((num / 100).toFixed(2));
}

export function generateLicenseKey(email) {
  const cleanEmail = String(email || '').toLowerCase().trim();
  const hash = crypto
    .createHash('sha256')
    .update(cleanEmail + PUBLIC_SALT, 'utf8')
    .digest();
  const hex = hash.subarray(0, 16).toString('hex').toUpperCase();
  return [
    hex.slice(0, 4),
    hex.slice(4, 8),
    hex.slice(8, 12),
    hex.slice(12, 16),
  ].join('-');
}

export function verifyStripeSignature(rawBody, sigHeader, secret, toleranceSec = 300) {
  if (!sigHeader || !secret) return false;
  const parts = Object.fromEntries(
    String(sigHeader)
      .split(',')
      .map((kv) => {
        const idx = kv.indexOf('=');
        return idx > 0 ? [kv.slice(0, idx).trim(), kv.slice(idx + 1).trim()] : ['', ''];
      })
      .filter(([k]) => Boolean(k))
  );
  if (!parts.t || !parts.v1) return false;
  const ts = Number(parts.t);
  if (!Number.isFinite(ts) || Math.abs(Math.floor(Date.now() / 1000) - ts) > toleranceSec) {
    return false;
  }
  const signedPayload = `${parts.t}.${rawBody}`;
  const expected = crypto.createHmac('sha256', secret).update(signedPayload, 'utf8').digest('hex');
  if (expected.length !== parts.v1.length) return false;
  return crypto.timingSafeEqual(Buffer.from(expected, 'utf8'), Buffer.from(parts.v1, 'utf8'));
}

export function inferPlanTier(session) {
  const metadataPlan = session?.metadata?.plan;
  if (metadataPlan) return String(metadataPlan);
  const lineItems = session?.line_items?.data;
  if (Array.isArray(lineItems) && lineItems.length > 0) {
    const interval = lineItems[0]?.price?.recurring?.interval;
    if (interval === 'year') return 'penny_annual';
    if (interval === 'month') return 'penny_monthly';
  }
  if (session?.mode === 'payment') return 'penny_founding_lifetime';
  const norm = normalizeStripeAmount(session?.amount_total ?? 0, session?.currency || 'usd');
  if (norm >= 120) return 'penny_founding_lifetime';
  if (norm >= 25) return 'penny_annual';
  return 'penny_monthly';
}
