# Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `oe-init-build-env not found` or empty layer folders | `git submodule update --init --recursive` |
| `Layer meta-python depends on layer openembedded-layer` | Add `meta-oe` before `meta-python`. |
| `Do not use Bitbake as root` | Run as a normal user. |
| `User namespaces are not usable` (Ubuntu 24.04) | `sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0` (lowers a host security restriction until reboot). Ubuntu 22.04 avoids this. |
| Locale error at start | `sudo locale-gen en_US.UTF-8` |
| `do_fetch` fails for `data-logger` | Check that `SRCREV` is a full hash that was pushed to `master`. |
| Image contains an x86-64 binary (local mode) | `./clean.sh`, then rebuild. |
| `scp`: `sftp-server: not found` | Use `scp -O`. |
| `data-logger is not running` | `grep data-logger /var/log/messages` |
| No rows in the database | Send `SIGUSR1`. Rows appear after 900 samples or on `SIGUSR2`. |
| No data from the device | Check `ls /dev/ttyACM*` on the Pi. The init script uses `/dev/ttyACM0`. |
