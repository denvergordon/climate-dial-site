#!/bin/bash
# Wakes the car and turns climate on through the local proxy.
T=$(sed -n 's/.*"access_token" *: *"\([^"]*\)".*/\1/p' ~/tesla/tokens.json)
[ -z "$T" ] && { echo "NO TOKEN in ~/tesla/tokens.json"; exit 1; }
P=https://localhost:4443/api/1/vehicles
VIN=$(curl -sk $P -H "Authorization: Bearer $T" | sed -n 's/.*"vin" *: *"\([^"]*\)".*/\1/p')
[ -z "$VIN" ] && { echo "NO VIN - proxy or token problem"; exit 1; }
echo "Car found. Waking..."
curl -sk -X POST $P/$VIN/wake_up -H "Authorization: Bearer $T" | cut -c1-80; echo
for i in 1 2 3 4 5 6; do
  S=$(curl -sk $P/$VIN -H "Authorization: Bearer $T" | sed -n 's/.*"state" *: *"\([^"]*\)".*/\1/p')
  echo "state: $S"; [ "$S" = online ] && break; sleep 5
done
echo "Climate ON:"
curl -sk -X POST $P/$VIN/command/auto_conditioning_start -H "Authorization: Bearer $T"; echo
