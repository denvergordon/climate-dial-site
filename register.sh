#!/bin/bash
# Registers climate.mudrad.com with Tesla Fleet API. Secret is typed locally, never stored.
CID=243588cf-7ffe-4516-9fdd-cea0b3788f29
read -rsp "Paste Tesla client secret, then Enter: " SEC; echo
TOK=$(curl -s -X POST https://fleet-auth.prd.vn.cloud.tesla.com/oauth2/v3/token \
  -d grant_type=client_credentials -d client_id=$CID --data-urlencode "client_secret=$SEC" \
  --data-urlencode "scope=openid vehicle_device_data vehicle_cmds vehicle_charging_cmds" \
  --data-urlencode "audience=https://fleet-api.prd.na.vn.cloud.tesla.com" | sed -n 's/.*"access_token" *: *"\([^"]*\)".*/\1/p')
unset SEC
if [ -z "$TOK" ]; then echo "TOKEN FAILED - check the secret"; exit 1; fi
echo "Token OK. Registering..."
curl -s -X POST https://fleet-api.prd.na.vn.cloud.tesla.com/api/1/partner_accounts \
  -H "Authorization: Bearer $TOK" -H "Content-Type: application/json" -d '{"domain":"climate.mudrad.com"}' | cut -c1-300; echo
echo "Checking key Tesla has on file:"
curl -s "https://fleet-api.prd.na.vn.cloud.tesla.com/api/1/partner_accounts/public_key?domain=climate.mudrad.com" -H "Authorization: Bearer $TOK" | cut -c1-200; echo
echo DONE
