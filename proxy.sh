#!/bin/bash
# Starts the Tesla signing proxy on this phone (port 4443). Private key never leaves the phone.
cd ~/tesla || exit 1
if [ ! -f tls-cert.pem ]; then
  openssl req -x509 -nodes -newkey ec -pkeyopt ec_paramgen_curve:secp384r1 -days 3650 \
    -keyout tls-key.pem -out tls-cert.pem -subj /CN=pixel-proxy \
    -addext "subjectAltName=DNS:localhost,IP:127.0.0.1" 2>/dev/null && echo "TLS cert made"
fi
pkill -f tesla-http-proxy 2>/dev/null; sleep 1
nohup ~/tesla-http-proxy -tls-key tls-key.pem -cert tls-cert.pem -key-file private-key.pem \
  -host 0.0.0.0 -port 4443 > proxy.log 2>&1 &
sleep 3
if pgrep -f tesla-http-proxy >/dev/null; then echo "PROXY RUNNING on port 4443"; else echo "PROXY FAILED:"; tail -5 proxy.log; fi
