#!/bin/bash
# Usage: ./generateAlertTestTraffic.sh http://localhost:3000 [scenario] [minutes]
# Scenarios: pizza | auth | throughput | all (default all). Runs [minutes] (default 10), then stops itself.
# Briefly pushes ONE metric past its alert threshold so you can watch the alert go Pending -> Firing.
# Only uses requests the service already handles (bad logins, oversized orders, request bursts);
# it does not modify data beyond a few test orders. Lower the alert threshold temporarily if
# you don't want to hit production-sized numbers, then set it back.

if [ -z "$1" ]; then
  echo "Usage: $0 <host> [pizza|auth|throughput|all] [minutes]   e.g. $0 http://localhost:3000 pizza 10"
  exit 1
fi
host=$1
scenario=${2:-all}
minutes=${3:-10}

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

want() { [ "$scenario" = "all" ] || [ "$scenario" = "$1" ]; }

# 1. pizza: oversized orders (22 pizzas) every 10 seconds -> factory 500s, pizza_failures, slow pizza latency
if want pizza; then
  while true; do
    token=$(login d@jwt.com diner)
    items='{ "menuId": 1, "description": "Veggie", "price": 0.05 }'
    for ((i = 0; i < 21; i++)); do
      items+=', { "menuId": 1, "description": "Veggie", "price": 0.05 }'
    done
    echo "Bought too many pizzas... $(curl -s -o /dev/null -w '%{http_code}' -X POST "$host/api/order" \
      -H 'Content-Type: application/json' -H "Authorization: Bearer $token" \
      -d "{\"franchiseId\": 1, \"storeId\":1, \"items\":[$items]}")"
    curl -s -o /dev/null -X DELETE "$host/api/auth" -H "Authorization: Bearer $token"
    sleep 10
  done &
  pids+=($!)
fi

# 2. auth: bad logins about 3 per second -> auth failure spike, 404s
if want auth; then
  while true; do
    echo "Invalid login... $(curl -s -o /dev/null -w '%{http_code}' -X PUT "$host/api/auth" \
      -H 'Content-Type: application/json' -d '{"email":"unknown@jwt.com","password":"bad"}')"
    sleep 0.3
  done &
  pids+=($!)
fi

# 3. throughput: menu requests about 10 per second -> HTTP request rate spike
if want throughput; then
  for n in 1 2 3 4 5; do
    while true; do
      echo "Requesting menu... $(curl -s -o /dev/null -w '%{http_code}' "$host/api/order/menu")"
      sleep 0.5
    done &
    pids+=($!)
  done
fi

echo "Running '$scenario' alert test against $host for $minutes minutes. Press CTRL-C to stop early."
sleep $((minutes * 60))
cleanup
