# Security Policy

## Reporting a Vulnerability

If you discover a security issue in Nula, please open a private security advisory on GitHub (`orva-dev/nula` → **Security → Advisories → Report a vulnerability**) rather than filing a public issue with exploit details.

Do not include credentials, private browsing databases, cookies, or personal profiles in bug reports or test fixtures.

## Privacy Scope

- Normal browsing stores session and library snapshots locally in `~/Library/Application Support/Nula/Library.sqlite` (`PRAGMA secure_delete=ON`), preferences in `dev.orva.nula` defaults, and website data in per-profile `WKWebsiteDataStore` containers.
- Private windows use an in-memory library and `WKWebsiteDataStore.nonPersistent()`, which is discarded when the private window closes. Private mode prevents local history recording; it is not a VPN and does not hide network traffic from websites, ISPs, or the operating system.
- Built-in WebKit content blocking (`WKContentRuleList`) and URL tracking-parameter stripping reduce tracking and ads substantially, though no static rule list can guarantee blocking 100% of third-party scripts.
