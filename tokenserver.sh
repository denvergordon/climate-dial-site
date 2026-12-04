#!/bin/bash
# tokenserver.sh - runs in the Pixel Debian Terminal.
# Keeps the Tesla access token fresh and serves it to the climate dial
# at http://0.0.0.0:8081/token (plain text, current access token).
#
# Uses ~/tesla/tokens.json (must already have a refresh_token from auth.sh).
# auth.sh and register.sh did not save the Tesla client secret, so this
# script prompts for it once and stores it at ~/tesla/secret (chmod 600).
# Tesla rotates refresh tokens: each refresh rewrites tokens.json.
#
# Usage: bash tokenserver.sh
# Restarts any previous copy (same idea as proxy.sh).
# Log: ~/tesla/tokenserver.log
# Stop: pkill -f tokenserver.sh
set -u

CID=243588cf-7ffe-4516-9fdd-cea0b3788f29
TOKEN_URL=https://fleet-auth.prd.vn.cloud.tesla.com/oauth2/v3/token
DIR=$HOME/tesla
TOKENS=$DIR/tokens.json
SECRET_FILE=$DIR/secret
PORT=8081
REFRESH_EVERY=21600
LOG=$DIR/tokenserver.log
PIDFILE=$DIR/tokenserver.pid
PY=$DIR/tokenserver/server.py

mkdir -p $DIR/tokenserver

ensure_secret() {
  if [ -s $SECRET_FILE ]; then
    return 0
  fi
  echo No ~/tesla/secret yet. Paste the Tesla client secret, then Enter.
  read -rsp "Secret: " SEC
  echo
  if [ -z "$SEC" ]; then
    echo NO SECRET ENTERED
    return 1
  fi
  umask 077
  printf "%s\n" "$SEC" > $SECRET_FILE
  unset SEC
  chmod 600 $SECRET_FILE
  echo SECRET SAVED to ~/tesla/secret
}

refresh() {
  if [ ! -f $TOKENS ]; then
    echo NO $TOKENS
    return 1
  fi
  if [ ! -s $SECRET_FILE ]; then
    echo NO $SECRET_FILE
    return 1
  fi
  RT=$(sed -n "s/.*\"refresh_token\" *: *\"\([^\"]*\)\".*/\1/p" $TOKENS)
  SEC=$(tr -d "\r\n " < $SECRET_FILE)
  if [ -z "$RT" ]; then
    echo NO refresh_token IN FILE
    return 1
  fi
  TMP=$DIR/tokens.new
  CODE=$(curl -s -o $TMP -w "%{http_code}" -X POST $TOKEN_URL \
    -d grant_type=refresh_token -d client_id=$CID \
    --data-urlencode "refresh_token=$RT" --data-urlencode "client_secret=$SEC")
  unset SEC
  if [ "$CODE" = 200 ] && grep -q access_token $TMP && grep -q refresh_token $TMP; then
    mv $TMP $TOKENS
    chmod 600 $TOKENS
    echo "$(date) REFRESH OK"
    return 0
  fi
  echo "$(date) REFRESH FAILED http $CODE: $(cut -c1-160 $TMP 2>/dev/null)"
  rm -f $TMP
  return 1
}

write_server() {
  cat > $PY << PYEOF
import http.server, json, os
TOKENS = os.path.expanduser("~/tesla/tokens.json")
PORT = 8081
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.split("?")[0] != "/token":
            self.send_response(404)
            self.end_headers()
            return
        tok = ""
        try:
            with open(TOKENS) as f:
                tok = json.load(f).get("access_token", "") or ""
        except Exception:
            tok = ""
        body = tok.encode()
        self.send_response(200 if tok else 503)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def log_message(self, fmt, *args):
        pass
http.server.ThreadingHTTPServer(("0.0.0.0", PORT), H).serve_forever()
PYEOF
}

stop_old() {
  if [ -f $PIDFILE ]; then
    OLD=$(cat $PIDFILE)
    if [ -n "${OLD:-}" ]; then
      pkill -P $OLD 2>/dev/null
      kill $OLD 2>/dev/null
    fi
    rm -f $PIDFILE
  fi
  pkill -f tesla/tokenserver/server.py 2>/dev/null
  pkill -f "tokenserver.sh run" 2>/dev/null
  sleep 1
}

if [ "${1-}" != run ]; then
  if [ ! -f $TOKENS ]; then
    echo NO $TOKENS - run auth.sh first
    exit 1
  fi
  ensure_secret || exit 1
  stop_old
  write_server
  nohup bash "$0" run >> $LOG 2>&1 &
  echo $! > $PIDFILE
  sleep 2
  if kill -0 $(cat $PIDFILE) 2>/dev/null; then
    echo TOKEN SERVER RUNNING on port $PORT
    tail -5 $LOG
    exit 0
  fi
  echo TOKEN SERVER FAILED
  tail -10 $LOG
  exit 1
fi

# ---- daemon (logs go to tokenserver.log via nohup) ----
write_server
pkill -f tesla/tokenserver/server.py 2>/dev/null
nohup python3 $PY >> $LOG 2>&1 &
sleep 1
if pgrep -f tesla/tokenserver/server.py >/dev/null; then
  echo "$(date) TOKEN SERVER LISTENING ON PORT $PORT"
else
  echo "$(date) TOKEN SERVER FAILED TO BIND $PORT"
  exit 1
fi

refresh
while true; do
  sleep $REFRESH_EVERY
  refresh
done
