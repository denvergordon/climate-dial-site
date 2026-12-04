#!/bin/bash
# termux.sh - run inside Termux on the Pixel (native Android, not the Terminal VM).
# Installs openssl and curl, downloads the static arm64 tesla-http-proxy from
# climate.mudrad.com, sets up the Tesla private key and a self-signed TLS cert,
# and starts the proxy on 0.0.0.0:4443.
#
# Before running, in the Terminal VM copy the private key to shared storage:
#   cp ~/tesla/private-key.pem /mnt/shared/Download/
#
# Run in Termux:
#   curl -sO https://climate.mudrad.com/termux.sh ; bash termux.sh
# Safe to run again: it restarts the proxy.
set -u

DIR=$HOME/tesla
BIN=$DIR/tesla-http-proxy
KEY=$DIR/private-key.pem
URL=https://climate.mudrad.com/tesla-http-proxy
LOG=$DIR/proxy.log
DL1=$HOME/storage/shared/Download/private-key.pem
DL2=$HOME/storage/downloads/private-key.pem

mkdir -p $DIR
chmod 700 $DIR

echo == Installing openssl and curl
pkg update -y >/dev/null 2>&1
pkg install -y openssl curl iproute2 >/dev/null 2>&1
if ! command -v openssl >/dev/null || ! command -v curl >/dev/null; then
  echo PACKAGE INSTALL FAILED - check internet and run again
  exit 1
fi

echo == Checking storage access
if [ ! -d $HOME/storage/shared ]; then
  echo Termux needs storage access. Tap Allow on the popup.
  termux-setup-storage
  sleep 5
fi

echo == Getting tesla-http-proxy
if [ ! -x $BIN ]; then
  if curl -fsSL -o $BIN.new $URL; then
    mv $BIN.new $BIN
    chmod 700 $BIN
    echo PROXY BINARY DOWNLOADED
  else
    echo PROXY BINARY DOWNLOAD FAILED
    rm -f $BIN.new
    exit 1
  fi
fi

echo == Checking Tesla private key
if [ ! -s $KEY ]; then
  SRC=
  [ -s $DL1 ] && SRC=$DL1
  [ -z "$SRC" ] && [ -s $DL2 ] && SRC=$DL2
  if [ -z "$SRC" ]; then
    echo PRIVATE KEY NOT FOUND
    echo In the Terminal VM run: cp ~/tesla/private-key.pem /mnt/shared/Download/
    echo Then run this script again in Termux.
    exit 1
  fi
  if ! grep -q "PRIVATE KEY" $SRC; then
    echo FILE IN DOWNLOAD IS NOT A PRIVATE KEY
    exit 1
  fi
  cp $SRC $KEY
  chmod 600 $KEY
  echo PRIVATE KEY COPIED to ~/tesla
  echo Now delete the shared copy: $SRC
else
  chmod 600 $KEY
  echo PRIVATE KEY already in ~/tesla
fi

echo == TLS certificate
if [ ! -f $DIR/tls-cert.pem ] || [ ! -f $DIR/tls-key.pem ]; then
  openssl req -x509 -nodes -newkey ec -pkeyopt ec_paramgen_curve:secp384r1 -days 3650 \
    -keyout $DIR/tls-key.pem -out $DIR/tls-cert.pem -subj /CN=pixel-proxy \
    -addext "subjectAltName=DNS:localhost,IP:127.0.0.1" 2>/dev/null
  chmod 600 $DIR/tls-key.pem
  echo TLS CERT MADE
else
  echo TLS CERT already there
fi

command -v termux-wake-lock >/dev/null && termux-wake-lock

echo == Starting proxy
pkill -f tesla-http-proxy 2>/dev/null
sleep 1
cd $DIR
nohup $BIN -tls-key tls-key.pem -cert tls-cert.pem -key-file private-key.pem \
  -host 0.0.0.0 -port 4443 > $LOG 2>&1 &
sleep 3
if pgrep -f tesla-http-proxy >/dev/null; then
  echo PROXY RUNNING on port 4443
else
  echo PROXY FAILED:
  tail -8 $LOG
  exit 1
fi

echo == Phone IP addresses - tell us the home Wi-Fi one
if command -v ip >/dev/null; then
  ip -4 addr 2>/dev/null | grep inet
elif command -v ifconfig >/dev/null; then
  ifconfig 2>/dev/null | grep "inet "
else
  echo NO ip OR ifconfig - run: pkg install iproute2
fi
