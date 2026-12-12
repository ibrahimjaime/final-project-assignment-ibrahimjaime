# meta-data-logger

Yocto layer for the Data Logging System.

| Recipe | Result |
|---|---|
| `data-logger` | daemon, init script, database schema, `/var/lib/telemetry` |
| `core-image-data-logger` | image with `data-logger`, `sqlite3` and an SSH server |

Depends on `openembedded-core` and `meta-oe` (for `libserialport`). Built and
configured for release `kirkstone`. See the [main README](../README.md).
