#!/bin/bash
# Exchanges Tesla login code for user tokens, saved only on this phone in ~/tesla/tokens.json
CID=243588cf-7ffe-4516-9fdd-cea0b3788f29
read -rp "Paste the full localhost callback URL, then Enter: " URL
CODE=$(echo "$URL" | sed -n 's/.*[?&]code=\([^&]*\).*/\1/p')
[ -z "$CODE" ] && { echo "NO CODE FOUND in that URL"; exit 1; }
read -rsp "Paste Tesla client secret, then Enter: " SEC; echo
mkdir -p ~/tesla
curl -s -X POST https://fleet-auth.prd.vn.cloud.tesla.com/oauth2/v3/token \
  -d grant_type=authorization_code -d client_id=$CID --data-urlencode "client_secret=$SEC" \
  --data-urlencode "code=$CODE" --data-urlencode "redirect_uri=http://localhost:8080/callback" \
  --data-urlencode "audience=https://fleet-api.prd.na.vn.cloud.tesla.com" > ~/tesla/tokens.json
unset SEC; chmod 600 ~/tesla/tokens.json
if grep -q refresh_token ~/tesla/tokens.json; then echo "TOKENS SAVED OK"; else echo "FAILED:"; cut -c1-200 ~/tesla/tokens.json; fi
