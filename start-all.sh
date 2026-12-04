#!/bin/bash
# Starts or restarts tesla-http-proxy (port 4443) and the token server (port 8081).
# Android Terminal will pop up asking to allow those ports so hotspot clients
# (the climate dial at the gateway 10.233.13.50) can reach them. Allow both.
set -u
mkdir -p $HOME/tesla
cd $HOME
curl -fsO https://climate.mudrad.com/proxy.sh || { echo FAILED to download proxy.sh; exit 1; }
curl -fsO https://climate.mudrad.com/tokenserver.sh || { echo FAILED to download tokenserver.sh; exit 1; }
bash proxy.sh
bash tokenserver.sh
