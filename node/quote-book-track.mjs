/**
 * Warp Freight API — quote → book → track in Node.js (no deps).
 *
 * Requires: Node 20+, $WARP_API_KEY env var
 *   export WARP_API_KEY="wak_test_..."   # or wak_live_*
 *
 * Run:  node quote-book-track.mjs
 */
const WARP_API_KEY = process.env.WARP_API_KEY;
if (!WARP_API_KEY) {
  console.error('ERROR: WARP_API_KEY env var is not set.');
  console.error('       export WARP_API_KEY="wak_test_..."');
  process.exit(1);
}

const BASE = 'https://www.wearewarp.com/api/v1/warp';
const PICKUP_DATE = '2026-06-25';

const headers = {
  Authorization: `Bearer ${WARP_API_KEY}`,
  'Content-Type': 'application/json',
};

async function call(method, path, body) {
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!res.ok) {
    throw new Error(`${method} ${path} → ${res.status}: ${await res.text()}`);
  }
  return res.json();
}

console.log('─── 1. Quote LTL 90007 → 90038, pickup', PICKUP_DATE, '───');
const quoteResp = await call('POST', '/freight/quote', {
  pickupZip: '90007',
  deliveryZip: '90038',
  pickupDate: PICKUP_DATE,
  pallets: 1,
  weightPerPallet: 500,
});
console.log(JSON.stringify(quoteResp, null, 2));

const quote = quoteResp.quotes?.[0];
if (!quote?.quoteId) {
  throw new Error('No quote returned for this lane');
}
console.log(`\n  ✓ Quote ID: ${quote.quoteId}`);
console.log(`  ✓ Rate:     $${quote.rate}`);
console.log(`  ✓ Transit:  ${quote.transitDays} day(s)`);

console.log('\n─── 2. Book the quote ───');
const bookResp = await call('POST', '/freight/book', {
  quoteId: quote.quoteId,
  pickupDate: PICKUP_DATE,
  pallets: 1,
  weightPerPallet: 500,
  pickup: {
    company: 'Acme Shipping',
    contact: 'Pickup Operator',
    phone: '3105551234',
    email: 'ops@example.com',
    street: '1234 S Hoover St',
    city: 'Los Angeles',
    state: 'CA',
    zip: '90007',
  },
  delivery: {
    company: 'Acme Receiving',
    contact: 'Delivery Operator',
    phone: '3105551234',
    email: 'ops@example.com',
    street: '6464 Sunset Blvd',
    city: 'Los Angeles',
    state: 'CA',
    zip: '90038',
  },
});
console.log(JSON.stringify(bookResp, null, 2));
console.log(`\n  ✓ Tracking #: ${bookResp.trackingNumber}`);
console.log(`  ✓ Order ID:   ${bookResp.orderId}`);
console.log(`  ✓ Charged:    $${bookResp.charged}`);

console.log('\n─── 3. Track the new shipment ───');
const trackResp = await call('GET', `/freight/track/${bookResp.trackingNumber}`);
console.log(JSON.stringify(trackResp, null, 2));

console.log('\n✓ Done.');
