# batt

Battery charge thresholds for the HONOR BRI-XX (SUNWODA BASE-BAT).
From the dotfiles root, run `sudo sh linux/batt/install.sh` to install or update
the root-owned copies. Requires Python 3 with PyGObject and systemd.

```sh
batt                        # show actual thresholds and battery state
batt 80                     # end=80, start stays as it is (until reboot)
batt 100                    # charge to full, start stays as it is
batt 70 80                  # start=70, end=80 (until reboot)
batt -s 60                  # change only start
batt -e 100                 # change only end (same as `batt 100`)
batt 70 80 --default        # save as boot default and apply
batt off                    # 0/100 until reboot
batt off --default          # charge to 100% persistently
batt reset                  # drop the temporary change, apply the saved default
```

Status is unprivileged. Changes use sudo. A change without `--default` lives in
`/run/batt` and only lasts until reboot; `--default` stores the resolved pair in
`/var/lib/batt/config`. One bare number means `end`; when only one bound is
given, the other is taken from the current hardware thresholds, and
`start < end` is enforced. `batt.service` reapplies the saved default (or an
active temporary change) on boot, resume and AC events, and re-applies it if
the controller resets the thresholds.

To check persistence, run `batt` after rebooting or resuming; allow a few
seconds for the service to settle. Check `journalctl -u batt -b` for errors.
To uninstall: `sudo systemctl disable --now batt.service`, remove
`/usr/local/bin/batt`, `/etc/systemd/system/batt.service`, `/var/lib/batt` and
`/run/batt`, then `sudo systemctl daemon-reload`.
