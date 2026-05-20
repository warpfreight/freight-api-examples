#!/usr/bin/env bash
#
# Warp Freight API — quote → book → track in pure curl + jq.
#
# Requires: bash, curl, jq, $WARP_API_KEY
#   export WARP_API_KEY="wak_test_..."   # or wak_live_*
#
# Books a 1-pallet 500-lb LTL from 90007 to 90038 with pickup on 2026-06-25.
# With a wak_test_* key, the booking is synthetic and your card is not charged.
# With wak_live_*, this charges ~$98.36 to your card on file.

set -euo pipefail

if [ -z "${WARP_API_KEY:-}" ]; then
  echo "ERROR: WARP_API_KEY env var is not set." >&2
  echo "       export WARP_API_KEY=\"wak_test_...\"" >&2
  exit 1
fi

BASE="https://www.wearewarp.com/api/v1/warp"
PICKUP_DATE="2026-06-25"

echo "─── 1. Quote LTL 90007 → 90038, pickup ${PICKUP_DATE} ───"
QUOTE_RESPONSE=$(curl -fsS -X POST "${BASE}/freight/quote" \
  -H "Authorization: Bearer ${WARP_API_KEY}" \
  -H "Content-Type: application/json" \
  -d '{
    "pickupZip": "90007",
    "deliveryZip": "90038",
    "pickupDate": "'"${PICKUP_DATE}"'",
    "pallets": 1,
    "weightPerPallet": 500
  }')

echo "${QUOTE_RESPONSE}" | jq

QUOTE_ID=$(echo "${QUOTE_RESPONSE}" | jq -r '.quotes[0].quoteId')
RATE=$(echo "${QUOTE_RESPONSE}" | jq -r '.quotes[0].rate')
TRANSIT=$(echo "${QUOTE_RESPONSE}" | jq -r '.quotes[0].transitDays')

if [ "${QUOTE_ID}" = "null" ] || [ -z "${QUOTE_ID}" ]; then
  echo "ERROR: no quote returned for this lane" >&2
  exit 1
fi

echo
echo "  ✓ Quote ID: ${QUOTE_ID}"
echo "  ✓ Rate:     \$${RATE}"
echo "  ✓ Transit:  ${TRANSIT} day(s)"

echo
echo "─── 2. Book the quote ───"
BOOK_RESPONSE=$(curl -fsS -X POST "${BASE}/freight/book" \
  -H "Authorization: Bearer ${WARP_API_KEY}" \
  -H "Content-Type: application/json" \
  -d '{
    "quoteId": "'"${QUOTE_ID}"'",
    "pickupDate": "'"${PICKUP_DATE}"'",
    "pallets": 1,
    "weightPerPallet": 500,
    "pickup": {
      "company": "Acme Shipping",
      "contact": "Pickup Operator",
      "phone": "3105551234",
      "email": "ops@example.com",
      "street": "1234 S Hoover St",
      "city": "Los Angeles",
      "state": "CA",
      "zip": "90007"
    },
    "delivery": {
      "company": "Acme Receiving",
      "contact": "Delivery Operator",
      "phone": "3105551234",
      "email": "ops@example.com",
      "street": "6464 Sunset Blvd",
      "city": "Los Angeles",
      "state": "CA",
      "zip": "90038"
    }
  }')

echo "${BOOK_RESPONSE}" | jq

TRACKING=$(echo "${BOOK_RESPONSE}" | jq -r '.trackingNumber')
ORDER_ID=$(echo "${BOOK_RESPONSE}" | jq -r '.orderId')
CHARGED=$(echo "${BOOK_RESPONSE}" | jq -r '.charged')

echo
echo "  ✓ Tracking #: ${TRACKING}"
echo "  ✓ Order ID:   ${ORDER_ID}"
echo "  ✓ Charged:    \$${CHARGED}"

echo
echo "─── 3. Track the new shipment ───"
curl -fsS "${BASE}/freight/track/${TRACKING}" \
  -H "Authorization: Bearer ${WARP_API_KEY}" | jq

echo
echo "✓ Done."
