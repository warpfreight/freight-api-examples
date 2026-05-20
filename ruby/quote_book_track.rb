#!/usr/bin/env ruby
#
# Warp Freight API — quote → book → track in Ruby (stdlib only).
#
# Requires: Ruby 3+, $WARP_API_KEY env var
#   export WARP_API_KEY="wak_test_..."   # or wak_live_*
#
# Run:  ruby quote_book_track.rb

require 'json'
require 'net/http'
require 'uri'

WARP_API_KEY = ENV['WARP_API_KEY']
unless WARP_API_KEY
  warn 'ERROR: WARP_API_KEY env var is not set.'
  warn '       export WARP_API_KEY="wak_test_..."'
  exit 1
end

BASE = 'https://www.wearewarp.com/api/v1/warp'
PICKUP_DATE = '2026-06-25'

def call(method, path, body = nil)
  uri = URI("#{BASE}#{path}")
  http = Net::HTTP.new(uri.host, uri.port)
  http.use_ssl = true
  http.read_timeout = 30

  req = case method
        when 'GET'  then Net::HTTP::Get.new(uri)
        when 'POST' then Net::HTTP::Post.new(uri)
        end
  req['Authorization'] = "Bearer #{WARP_API_KEY}"
  req['Content-Type'] = 'application/json'
  req.body = body.to_json if body

  res = http.request(req)
  raise "#{method} #{path} → #{res.code}: #{res.body}" unless res.code.to_i < 400

  JSON.parse(res.body)
end

puts "─── 1. Quote LTL 90007 → 90038, pickup #{PICKUP_DATE} ───"
quote_resp = call('POST', '/freight/quote', {
                    pickupZip: '90007',
                    deliveryZip: '90038',
                    pickupDate: PICKUP_DATE,
                    pallets: 1,
                    weightPerPallet: 500
                  })
puts JSON.pretty_generate(quote_resp)

quotes = quote_resp['quotes'] || []
if quotes.empty?
  warn 'ERROR: no quote returned for this lane'
  exit 1
end

quote = quotes[0]
quote_id = quote['quoteId']
puts "\n  ✓ Quote ID: #{quote_id}"
puts "  ✓ Rate:     $#{quote['rate']}"
puts "  ✓ Transit:  #{quote['transitDays']} day(s)"

puts "\n─── 2. Book the quote ───"
book_resp = call('POST', '/freight/book', {
                   quoteId: quote_id,
                   pickupDate: PICKUP_DATE,
                   pallets: 1,
                   weightPerPallet: 500,
                   pickup: {
                     company: 'Acme Shipping', contact: 'Pickup Operator',
                     phone: '3105551234', email: 'ops@example.com',
                     street: '1234 S Hoover St', city: 'Los Angeles',
                     state: 'CA', zip: '90007'
                   },
                   delivery: {
                     company: 'Acme Receiving', contact: 'Delivery Operator',
                     phone: '3105551234', email: 'ops@example.com',
                     street: '6464 Sunset Blvd', city: 'Los Angeles',
                     state: 'CA', zip: '90038'
                   }
                 })
puts JSON.pretty_generate(book_resp)

tracking_number = book_resp['trackingNumber']
puts "\n  ✓ Tracking #: #{tracking_number}"
puts "  ✓ Order ID:   #{book_resp['orderId']}"
puts "  ✓ Charged:    $#{book_resp['charged']}"

puts "\n─── 3. Track the new shipment ───"
track_resp = call('GET', "/freight/track/#{tracking_number}")
puts JSON.pretty_generate(track_resp)

puts "\n✓ Done."
