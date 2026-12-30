# Quiet hours on adam

From 22:00 to 08:00 local time, [tank-quiet](../hosts/adam/disks.nix) puts
each disk into standby after 20 minutes without I/O. Playback, imports and
syncs can still wake the disks. Check `journalctl -u tank-quiet` for spinups.

Silo and CoolerControl keep the settings below in their own state. Configure
them after a fresh install, not on every rebuild.

## Silo

In the admin task scheduler, edit the daily triggers below. Leave startup
and interval triggers alone. [Nix sets the backup time](../modules/homelab/silo.nix)
to 08:10 separately.

| Task | Local time |
| --- | --- |
| `scan_libraries` | 10:00 |
| `sync_markers` | 10:30 |
| `detect_intro_markers` | 11:30 |
| `contribute_markers` | 12:30, plus up to four hours of jitter |
| `rebuild_release_interest` | 13:00 |
| `database_maintenance` | 15:00 |
| `setting_mutations_retention` | 15:10 |

Set the recommendation schedules in the admin settings. These are cron
expressions, not task triggers.

| Setting | Cron |
| --- | --- |
| `recommendations.embeddings_cron` | `0 12 * * *` |
| `recommendations.taste_profiles_cron` | `0 13 * * *` |
| `recommendations.cowatch_cron` | `30 13 * * *` |
| `recommendations.recommendations_cron` | `0 14 * * *` |

## CoolerControl

1. Add a temperature file sensor named `tank-floor` reading `/run/tank-intake`.
   The file contains `60000` by default and `0` only when both disks report
   standby during quiet hours.
2. Add a mix sensor named `tank-intake` using the maximum of `tank-floor`
   and the CPU temperature. On adam the existing `Ambient` sensor reads the CPU.
3. Set the intake on `nct6687` channel `fan4` to use `tank-intake`. Use 28%
   through 50 °C, 30% at 60 °C, 55% at 75 °C and 100% from 85 °C. The fan
   stalled at 20%. Check its RPM after applying the curve.

Keep the A380 sensor disabled. [Polling it wakes the GPU](../hosts/adam/hardware.nix).
