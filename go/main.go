// Warp Freight API — quote → book → track in Go (stdlib only).
//
// Requires: Go 1.21+, $WARP_API_KEY env var
//   export WARP_API_KEY="wak_test_..."   // or wak_live_*
//
// Run:  go run main.go
package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"os"
	"time"
)

const (
	base       = "https://www.wearewarp.com/api/v1/warp"
	pickupDate = "2026-06-25"
)

var apiKey = os.Getenv("WARP_API_KEY")

func call(method, path string, body any) (map[string]any, error) {
	var reqBody io.Reader
	if body != nil {
		b, err := json.Marshal(body)
		if err != nil {
			return nil, err
		}
		reqBody = bytes.NewReader(b)
	}
	req, err := http.NewRequest(method, base+path, reqBody)
	if err != nil {
		return nil, err
	}
	req.Header.Set("Authorization", "Bearer "+apiKey)
	req.Header.Set("Content-Type", "application/json")

	client := &http.Client{Timeout: 30 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	respBody, _ := io.ReadAll(resp.Body)
	if resp.StatusCode >= 400 {
		return nil, fmt.Errorf("%s %s → %d: %s", method, path, resp.StatusCode, string(respBody))
	}
	var out map[string]any
	if err := json.Unmarshal(respBody, &out); err != nil {
		return nil, err
	}
	return out, nil
}

func main() {
	if apiKey == "" {
		fmt.Fprintln(os.Stderr, `ERROR: WARP_API_KEY env var is not set.`)
		fmt.Fprintln(os.Stderr, `       export WARP_API_KEY="wak_test_..."`)
		os.Exit(1)
	}

	fmt.Printf("─── 1. Quote LTL 90007 → 90038, pickup %s ───\n", pickupDate)
	quoteResp, err := call("POST", "/freight/quote", map[string]any{
		"pickupZip":       "90007",
		"deliveryZip":     "90038",
		"pickupDate":      pickupDate,
		"pallets":         1,
		"weightPerPallet": 500,
	})
	if err != nil {
		panic(err)
	}
	prettyPrint(quoteResp)

	quotes, _ := quoteResp["quotes"].([]any)
	if len(quotes) == 0 {
		fmt.Fprintln(os.Stderr, "ERROR: no quote returned for this lane")
		os.Exit(1)
	}
	q := quotes[0].(map[string]any)
	quoteID := q["quoteId"].(string)
	fmt.Printf("\n  ✓ Quote ID: %s\n", quoteID)
	fmt.Printf("  ✓ Rate:     $%v\n", q["rate"])
	fmt.Printf("  ✓ Transit:  %v day(s)\n", q["transitDays"])

	fmt.Println("\n─── 2. Book the quote ───")
	bookResp, err := call("POST", "/freight/book", map[string]any{
		"quoteId":         quoteID,
		"pickupDate":      pickupDate,
		"pallets":         1,
		"weightPerPallet": 500,
		"pickup": map[string]any{
			"company": "Acme Shipping", "contact": "Pickup Operator",
			"phone": "3105551234", "email": "ops@example.com",
			"street": "1234 S Hoover St", "city": "Los Angeles",
			"state": "CA", "zip": "90007",
		},
		"delivery": map[string]any{
			"company": "Acme Receiving", "contact": "Delivery Operator",
			"phone": "3105551234", "email": "ops@example.com",
			"street": "6464 Sunset Blvd", "city": "Los Angeles",
			"state": "CA", "zip": "90038",
		},
	})
	if err != nil {
		panic(err)
	}
	prettyPrint(bookResp)

	tracking := bookResp["trackingNumber"].(string)
	fmt.Printf("\n  ✓ Tracking #: %s\n", tracking)
	fmt.Printf("  ✓ Order ID:   %v\n", bookResp["orderId"])
	fmt.Printf("  ✓ Charged:    $%v\n", bookResp["charged"])

	fmt.Println("\n─── 3. Track the new shipment ───")
	trackResp, err := call("GET", "/freight/track/"+tracking, nil)
	if err != nil {
		panic(err)
	}
	prettyPrint(trackResp)

	fmt.Println("\n✓ Done.")
}

func prettyPrint(v any) {
	b, _ := json.MarshalIndent(v, "", "  ")
	fmt.Println(string(b))
}
