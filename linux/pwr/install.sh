#!/bin/sh
set -eu
cd "$(dirname "$0")"
/usr/bin/python3 -I -c 'from gi.repository import Gio, GLib'
install -Dm755 pwr /usr/local/bin/pwr
install -Dm644 pwr.service /etc/systemd/system/pwr.service
systemctl daemon-reload
systemctl enable pwr.service
systemctl restart pwr.service
