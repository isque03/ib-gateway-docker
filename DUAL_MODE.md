# IB Gateway dual mode

This gateway is supported only through Veloxly's Keychain-backed launcher:

```bash
/Users/adamb/WORK/TRADING/VELOXLY/veloxly-server/scripts/boot-ib-gateway.sh
```

It requires `TRADING_MODE=both` and distinct live/paper Keychain credentials. Do not run raw Compose or put credentials in `.env` files.

Host access is localhost-only: live API `127.0.0.1:4001`, paper API `127.0.0.1:4002`, VNC `127.0.0.1:5900`. Docker-network clients use `ib-gateway:4003` (live) and `ib-gateway:4004` (paper).

The watchdog and weekly restart both recreate through the same launcher, so refreshed Keychain credentials and dual profile validation apply on every restart.
