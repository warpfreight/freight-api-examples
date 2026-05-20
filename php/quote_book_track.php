<?php
/**
 * Warp Freight API — quote → book → track in PHP (stdlib only).
 *
 * Requires: PHP 8+, ext-curl, $WARP_API_KEY env var
 *   export WARP_API_KEY="wak_test_..."   # or wak_live_*
 *
 * Run:  php quote_book_track.php
 */
declare(strict_types=1);

$apiKey = getenv('WARP_API_KEY');
if ($apiKey === false || $apiKey === '') {
    fwrite(STDERR, "ERROR: WARP_API_KEY env var is not set.\n");
    fwrite(STDERR, "       export WARP_API_KEY=\"wak_test_...\"\n");
    exit(1);
}

const BASE = 'https://www.wearewarp.com/api/v1/warp';
const PICKUP_DATE = '2026-06-25';

function call(string $method, string $path, ?array $body = null): array
{
    global $apiKey;
    $ch = curl_init(BASE . $path);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CUSTOMREQUEST => $method,
        CURLOPT_HTTPHEADER => [
            'Authorization: Bearer ' . $apiKey,
            'Content-Type: application/json',
        ],
        CURLOPT_TIMEOUT => 30,
    ]);
    if ($body !== null) {
        curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($body, JSON_THROW_ON_ERROR));
    }
    $res = curl_exec($ch);
    $code = curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);

    if ($code >= 400) {
        throw new RuntimeException("$method $path → $code: $res");
    }
    return json_decode($res, true, 512, JSON_THROW_ON_ERROR);
}

echo "─── 1. Quote LTL 90007 → 90038, pickup " . PICKUP_DATE . " ───\n";
$quoteResp = call('POST', '/freight/quote', [
    'pickupZip' => '90007',
    'deliveryZip' => '90038',
    'pickupDate' => PICKUP_DATE,
    'pallets' => 1,
    'weightPerPallet' => 500,
]);
echo json_encode($quoteResp, JSON_PRETTY_PRINT) . "\n";

$quotes = $quoteResp['quotes'] ?? [];
if (empty($quotes)) {
    fwrite(STDERR, "ERROR: no quote returned for this lane\n");
    exit(1);
}

$quote = $quotes[0];
$quoteId = $quote['quoteId'];
echo "\n  ✓ Quote ID: $quoteId\n";
echo "  ✓ Rate:     \${$quote['rate']}\n";
echo "  ✓ Transit:  {$quote['transitDays']} day(s)\n";

echo "\n─── 2. Book the quote ───\n";
$bookResp = call('POST', '/freight/book', [
    'quoteId' => $quoteId,
    'pickupDate' => PICKUP_DATE,
    'pallets' => 1,
    'weightPerPallet' => 500,
    'pickup' => [
        'company' => 'Acme Shipping', 'contact' => 'Pickup Operator',
        'phone' => '3105551234', 'email' => 'ops@example.com',
        'street' => '1234 S Hoover St', 'city' => 'Los Angeles',
        'state' => 'CA', 'zip' => '90007',
    ],
    'delivery' => [
        'company' => 'Acme Receiving', 'contact' => 'Delivery Operator',
        'phone' => '3105551234', 'email' => 'ops@example.com',
        'street' => '6464 Sunset Blvd', 'city' => 'Los Angeles',
        'state' => 'CA', 'zip' => '90038',
    ],
]);
echo json_encode($bookResp, JSON_PRETTY_PRINT) . "\n";

$tracking = $bookResp['trackingNumber'];
echo "\n  ✓ Tracking #: $tracking\n";
echo "  ✓ Order ID:   {$bookResp['orderId']}\n";
echo "  ✓ Charged:    \${$bookResp['charged']}\n";

echo "\n─── 3. Track the new shipment ───\n";
$trackResp = call('GET', "/freight/track/$tracking");
echo json_encode($trackResp, JSON_PRETTY_PRINT) . "\n";

echo "\n✓ Done.\n";
