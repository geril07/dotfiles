#!/bin/sh
set -eu
cd "$(dirname "$0")"
/usr/bin/python3 -I -c 'from gi.repository import Gio, GLib'
install -Dm755 batt /usr/local/bin/batt
install -Dm644 batt.service /etc/systemd/system/batt.service
systemctl daemon-reload
systemctl enable batt.service
systemctl restart batt.service
