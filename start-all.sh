#!/bin/bash
# Starts or restarts tesla-http-proxy (port 4443) and STOPS the token server.
# The climate dial now refreshes its own Tesla token, so the phone token
# server must not keep refreshing: refresh tokens rotate, and two refreshers
# would invalidate each other.
# Android Terminal may pop up asking to allow port 4443 for hotspot clients
# (the dial reaches the phone at the hotspot gateway 10.233.13.50). Allow it.
set -u
mkdir -p $HOME/tesla
if [ -f $HOME/tesla/tokenserver.pid ]; then
  OLD=$(cat $HOME/tesla/tokenserver.pid)
  [ -n "${OLD:-}" ] && kill $OLD 2>/dev/null
  rm -f $HOME/tesla/tokenserver.pid
fi
pkill -f "tokenserver.sh run" 2>/dev/null
pkill -f tesla/tokenserver/server.py 2>/dev/null
echo TOKEN SERVER STOPPED - dial refreshes its own token
cd $HOME
curl -fsO https://climate.mudrad.com/proxy.sh || { echo FAILED to download proxy.sh; exit 1; }
bash proxy.sh
