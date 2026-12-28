# Deploy and Host SonarQube on Railway

[![Deploy on Railway](https://railway.app/button.svg)](https://railway.com/deploy/sonarqube-1?utm_campaign=sonarqube)

![SonarQube projects dashboard](https://raw.githubusercontent.com/INAPP-Mobile/sonarqube/main/assets/screenshot.png)

SonarQube is the open-source continuous code inspection platform: bugs, vulnerabilities, code smells, test coverage and quality gates for 30+ languages, fed by scanners in your CI. This template deploys the official Community Build production-shaped — PostgreSQL companion, generated admin password seeded on first boot, private by default — with a zero-field form.

What gets deployed:

- **sonarqube** — official upstream image (Community Build 26.12, digest-pinned), public domain, `/data` volume for the search index, extensions and logs
- **postgres** — PostgreSQL 16 companion on a volume, private-network only

**First boot takes several minutes** while the schema and search index are created on the empty database — expected, not a failure. Then open your URL and log in as `admin` with the generated `ADMIN_PASSWORD` from the sonarqube service's Variables tab (the `Aa1!` prefix is part of the password — SonarQube's policy requires upper/lower/digit/special, which a bare generated secret cannot guarantee). No setup wizard, and the shipped upstream `admin`/`admin` default never stays live.

## About Hosting

SonarQube runs three JVMs in one container (web, compute engine, embedded Elasticsearch) against PostgreSQL. Two platform traps are handled for you: the embedded search engine normally refuses to start unless the host kernel has `vm.max_map_count >= 262144`, which Railway containers cannot set — the template enables upstream's documented bootstrap-check escape hatch — and the first-boot schema/index build outlasts Railway's default 300s healthcheck window, so `RAILWAY_HEALTHCHECK_TIMEOUT_SEC=1800` ships as a default. Secrets are generated at deploy, the database is auto-wired over the private network, authentication is forced on, and the server base URL is aligned with your Railway domain at boot.

| Setting | Value |
|---|---|
| Runtime | Java 25 (official `sonarqube:26.12.0.136340-community`, digest-pinned) |
| Plan | Hobby or above; ~2 GB RAM resident (upstream minimum) |
| Port | Railway-injected `$PORT`, mapped to `SONAR_WEB_PORT` |
| Persistence | `/data` volume (search index, extensions, logs) + Postgres volume |
| Healthcheck | `/api/system/status`, unauthenticated |

## Why Deploy SonarQube on Railway?

- **Code quality without per-seat SaaS** — quality gates, security hotspots and technical-debt tracking on your own instance, for every repo you own.
- **No shared default credential** — the upstream `admin`/`admin` login is replaced with a generated password on first boot and projects are private by default, unlike templates that leave the default login published in their overview.
- **CI-ready** — create a project, generate a token, point `sonar-scanner` (or the GitHub Action) at your Railway URL; results and gate status land in the UI.
- **Zero-field deploy** — nothing to invent or paste; the only value you read back is `ADMIN_PASSWORD`.
- **Yours to keep** — LGPL-3.0 Community Build, pinned image, your data in your own volumes.

## Common Use Cases

- A quality gate in GitHub Actions / GitLab CI that fails builds on new bugs and vulnerabilities
- Tracking technical debt and coverage trends across a team's repositories
- Security review of a codebase before release, with hotspot triage in the UI
- A self-hosted alternative to SonarCloud for private or regulated code

## Dependencies for SonarQube

SonarQube needs PostgreSQL (included as a companion service) and a scanner in your CI to submit analyses — the server itself needs no external account. LDAP, SAML and branch/PR analysis are paid-edition features upstream and are not part of the Community Build.

| Variable | Value | Notes |
|---|---|---|
| `ADMIN_PASSWORD` | generated | Seeded as the `admin` password on first boot; read it from the sonarqube Variables tab. |
| `RAILWAY_HEALTHCHECK_TIMEOUT_SEC` | `1800` | First boot takes several minutes; keep 1800 or the first deployment fails its healthcheck. |
| `PG_HOST` / `PG_PASSWORD` | auto-wired | Postgres companion over the private network; JDBC URL composed at boot. |
| `SONAR_ES_BOOTSTRAP_CHECKS_DISABLE` | `true` (baked) | Railway cannot set the host `vm.max_map_count` the embedded search demands. |
| `SONAR_TELEMETRY_ENABLE` | `false` (baked) | No usage telemetry phoned home. |

### Deployment Dependencies

- Hobby plan or above; SonarQube needs ~2 GB RAM (three JVMs) plus the Postgres companion
- Keep the sonarqube service at exactly one replica — Community Build does not scale horizontally
- Back up the Postgres volume and the `/data` volume together
- First analysis requires a scanner run from CI or your machine (token generated in the UI)

Upstream: [SonarSource/sonarqube](https://github.com/SonarSource/sonarqube) · [docs.sonarsource.com](https://docs.sonarsource.com/sonarqube-community-build/) · LGPL-3.0. Screenshot: SonarSource (upstream product page).
