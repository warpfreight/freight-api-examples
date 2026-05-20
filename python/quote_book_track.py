#!/usr/bin/env python3
"""
Warp Freight API — quote → book → track in Python (stdlib only).

Requires: Python 3.8+, $WARP_API_KEY env var
  export WARP_API_KEY="wak_test_..."   # or wak_live_*

Run:  python3 quote_book_track.py
"""
import json
import os
import sys
import urllib.request

WARP_API_KEY = os.environ.get("WARP_API_KEY")
if not WARP_API_KEY:
    print("ERROR: WARP_API_KEY env var is not set.", file=sys.stderr)
    print('       export WARP_API_KEY="wak_test_..."', file=sys.stderr)
    sys.exit(1)

BASE = "https://www.wearewarp.com/api/v1/warp"
PICKUP_DATE = "2026-06-25"


def call(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        f"{BASE}{path}",
        data=data,
        method=method,
        headers={
            "Authorization": f"Bearer {WARP_API_KEY}",
            "Content-Type": "application/json",
        },
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read())


print(f"─── 1. Quote LTL 90007 → 90038, pickup {PICKUP_DATE} ───")
quote_resp = call("POST", "/freight/quote", {
    "pickupZip": "90007",
    "deliveryZip": "90038",
    "pickupDate": PICKUP_DATE,
    "pallets": 1,
    "weightPerPallet": 500,
})
print(json.dumps(quote_resp, indent=2))

quotes = quote_resp.get("quotes", [])
if not quotes:
    print("ERROR: no quote returned for this lane", file=sys.stderr)
    sys.exit(1)

quote = quotes[0]
quote_id = quote["quoteId"]
print(f"\n  ✓ Quote ID: {quote_id}")
print(f"  ✓ Rate:     ${quote['rate']}")
print(f"  ✓ Transit:  {quote['transitDays']} day(s)")

print("\n─── 2. Book the quote ───")
book_resp = call("POST", "/freight/book", {
    "quoteId": quote_id,
    "pickupDate": PICKUP_DATE,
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
        "zip": "90007",
    },
    "delivery": {
        "company": "Acme Receiving",
        "contact": "Delivery Operator",
        "phone": "3105551234",
        "email": "ops@example.com",
        "street": "6464 Sunset Blvd",
        "city": "Los Angeles",
        "state": "CA",
        "zip": "90038",
    },
})
print(json.dumps(book_resp, indent=2))

tracking_number = book_resp["trackingNumber"]
print(f"\n  ✓ Tracking #: {tracking_number}")
print(f"  ✓ Order ID:   {book_resp['orderId']}")
print(f"  ✓ Charged:    ${book_resp['charged']}")

print("\n─── 3. Track the new shipment ───")
track_resp = call("GET", f"/freight/track/{tracking_number}")
print(json.dumps(track_resp, indent=2))

print("\n✓ Done.")
