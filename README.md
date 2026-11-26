# Multi-Chromium

Multi-instance installer for **Ungoogled Chromium in Docker** on an Ubuntu VPS, with a proxy manager.

## What it does

- Installs Docker (if missing) and runs **multiple Chromium instances** as containers.
- Each instance has its own HTTP/HTTPS ports and its own **random username & password**.
- Includes a proxy manager to route instances through different proxies.
- Chromium is accessible from any modern web browser — no desktop environment needed on the VPS.

## Requirements

- Ubuntu 20.04 / 22.04 / 24.04 (fresh VPS recommended)
- Root access

## Usage

```bash
chmod +x install_chromium_v2.sh
./install_chromium_v2.sh
```

Follow the on-screen prompts. At the end the script prints each instance's access URL and generated credentials — save them.

## License

MIT — see [LICENSE](LICENSE).
