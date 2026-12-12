# pwr

CPU ceilings for the Ryzen 7 8845HS with `amd-pstate-epp`. From the dotfiles
root, run `sudo sh linux/pwr/install.sh` to install or update the root-owned
copies. Requires Python 3 with PyGObject, systemd and `power-profiles-daemon`.

```sh
pwr                         # show actual hardware settings and selected preset
pwr eco                     # disable boost
pwr balanced                # 4.0 GHz
pwr responsive              # 4.2 GHz
pwr perf --for 30m          # 4.6 GHz for 30 minutes, then the saved default
pwr full                    # unrestricted boost until reset or reboot
pwr reset                   # cancel any override
pwr eco --default           # save and apply the boot default
```

Status is unprivileged. Changes use sudo. A new selection replaces any
previous override. Durations accept `s`, `m`, `h` or `d` (up to 7 days),
including time asleep.

The global default is `eco` unless set in `/var/lib/pwr/default`. Overrides
live in `/run/pwr` so reboot clears them. The service listens for power,
profile and resume events because PPD can rewrite per-policy boost. It
reapplies the selected CPU preset without changing the desktop profile.
Keep `powerprofilesctl` on `balanced` for its automatic battery-aware EPP.
The `pwr balanced` preset is independent of that profile.

To check persistence, run `pwr` after unplugging or resuming, allowing a few
seconds for both services to finish. Check `journalctl -u pwr -b` for errors.
Stop `pwr.service` before running a benchmark that controls CPU limits itself.
