#!/usr/bin/env bash
# Provision Penny Pro & Founding TestFlight Beta Stripe Payment Links
# Zero-DB Stripe Payment Links + SHA-256 License Key architecture.
# Usage: STRIPE_KEY="sk_live_..." ./packages/billing/create-payment-links.sh

set -euo pipefail

if [[ -z "${STRIPE_KEY:-}" ]]; then
  echo "Error: Set STRIPE_KEY environment variable first." >&2
  exit 1
fi

REDIRECT_URL="https://askpenny.bot/welcome.html?session_id={CHECKOUT_SESSION_ID}"

echo "1. Creating Stripe Product: Penny Pro (iOS TestFlight + Mac)..."
PROD_ID=$(curl -s https://api.stripe.com/v1/products \
  -u "$STRIPE_KEY:" \
  -d "name=Penny Pro (iOS & Mac)" \
  -d "statement_descriptor=ASKPENNY.BOT" \
  -d "metadata[app]=penny_ios" | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])")

echo "2. Creating Prices ($9.99/mo, $59/yr Founding Beta, $149 Lifetime)..."
PRICE_MO=$(curl -s https://api.stripe.com/v1/prices -u "$STRIPE_KEY:" \
  -d "product=$PROD_ID" -d "unit_amount=999" -d "currency=usd" \
  -d "recurring[interval]=month" | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])")

PRICE_YR=$(curl -s https://api.stripe.com/v1/prices -u "$STRIPE_KEY:" \
  -d "product=$PROD_ID" -d "unit_amount=5900" -d "currency=usd" \
  -d "recurring[interval]=year" | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])")

PRICE_LT=$(curl -s https://api.stripe.com/v1/prices -u "$STRIPE_KEY:" \
  -d "product=$PROD_ID" -d "unit_amount=14900" -d "currency=usd" | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])")

mk_link() {
  local price_id="$1"
  local plan_tag="$2"
  curl -s https://api.stripe.com/v1/payment_links -u "$STRIPE_KEY:" \
    -d "line_items[0][price]=$price_id" \
    -d "line_items[0][quantity]=1" \
    -d "allow_promotion_codes=true" \
    -d "customer_creation=always" \
    -d "metadata[plan]=$plan_tag" \
    -d "after_completion[type]=redirect" \
    -d "after_completion[redirect][url]=$REDIRECT_URL" | python3 -c "import sys,json; print(json.load(sys.stdin).get('url','ERROR'))"
}

echo "Monthly ($9.99/mo):        $(mk_link "$PRICE_MO" "penny_monthly")"
echo "Founding Beta ($59/yr):    $(mk_link "$PRICE_YR" "penny_annual")"
echo "Founding Lifetime ($149):  $(mk_link "$PRICE_LT" "penny_founding_lifetime")"
