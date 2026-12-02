#!/bin/bash
# Usage: ./generateBackgroundTraffic.sh https://pizza-service.yourdomain.com [hours]
# Gentle, realistic "normal day" traffic to leave running during the chaos window (default 8 hours).
# Only healthy requests: menu browsing, logins, small pizza orders. No bad logins, no oversized orders,
# so any pizza-order failure you see is the chaos, not this script.

if [ -z "$1" ]; then
  echo "Usage: $0 <host> [hours]   e.g. $0 https://pizza-service.yourdomain.com 8"
  exit 1
fi
host=$1
hours=${2:-8}

pids=()
cleanup() {
  echo "Stopping traffic..."
  kill "${pids[@]}" 2>/dev/null
  exit 0
}
trap cleanup INT TERM

login() { # $1=email $2=password -> prints token
  curl -s -X PUT "$host/api/auth" -H 'Content-Type: application/json' \
    -d "{\"email\":\"$1\", \"password\":\"$2\"}" | jq -r '.token'
}

# 1. Browse the menu every ~10 seconds (GET traffic)
while true; do
  echo "Requesting menu... $(curl -s -o /dev/null -w '%{http_code}' "$host/api/order/menu")"
  sleep $((8 + RANDOM % 5))
done &
pids+=($!)

# 2. Franchisee logs in, stays ~10 minutes, logs out (active users)
while true; do
  token=$(login f@jwt.com franchisee)
  echo "Login franchisee... $([ "$token" != "null" ] && echo ok || echo FAILED)"
  sleep 600
  curl -s -o /dev/null -X DELETE "$host/api/auth" -H "Authorization: Bearer $token"
  echo "Logout franchisee"
  sleep $((30 + RANDOM % 60))
done &
pids+=($!)

# 3. Diner logs in, buys 1 pizza every 30-60s for ~5 minutes, logs out (steady sales, revenue, pizza latency)
while true; do
  token=$(login d@jwt.com diner)
  echo "Login diner... $([ "$token" != "null" ] && echo ok || echo FAILED)"
  for i in 1 2 3 4 5 6 7 8 9 10; do
    echo "Bought a pizza... $(curl -s -o /dev/null -w '%{http_code}' -X POST "$host/api/order" \
      -H 'Content-Type: application/json' -H "Authorization: Bearer $token" \
      -d '{"franchiseId": 1, "storeId":1, "items":[{ "menuId": 1, "description": "Veggie", "price": 0.05 }]}')"
    sleep $((30 + RANDOM % 30))
  done
  curl -s -o /dev/null -X DELETE "$host/api/auth" -H "Authorization: Bearer $token"
  echo "Logout diner"
  sleep $((30 + RANDOM % 60))
done &
pids+=($!)

# 4. Diner checks their order history every ~2 minutes (authenticated GETs)
while true; do
  token=$(login d@jwt.com diner)
  echo "Order history... $(curl -s -o /dev/null -w '%{http_code}' "$host/api/order" -H "Authorization: Bearer $token")"
  curl -s -o /dev/null -X DELETE "$host/api/auth" -H "Authorization: Bearer $token"
  sleep $((100 + RANDOM % 40))
done &
pids+=($!)

echo "Generating background traffic against $host for $hours hours. Press CTRL-C to stop early."
sleep $((hours * 3600))
cleanup
