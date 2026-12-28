# SonarQube

Self-hosted [SonarQube](https://github.com/SonarSource/sonarqube) Community Build on Railway: continuous code inspection for bugs, vulnerabilities, code smells, coverage and quality gates across 30+ languages — fed by the SonarScanner in your CI, with results, history and gates in your own instance instead of a per-seat SaaS.

[![Deploy on Railway](https://railway.app/button.svg)](https://railway.com/deploy/sonarqube-1?utm_campaign=sonarqube)

![SonarQube projects dashboard](assets/screenshot.png)

What gets deployed:

- **sonarqube** — the official upstream image (Community Build 26.12, digest-pinned) with a public domain and a `/data` volume (search index, extensions, logs)
- **postgres** — PostgreSQL 16 companion on a volume, private-network only

Zero-field deploy: every secret is generated and the database is auto-wired. **First boot takes several minutes** (schema creation + search indexing on an empty database) — expected, not a failure; the template ships `RAILWAY_HEALTHCHECK_TIMEOUT_SEC=1800` so the first deployment is not failed early.

## First login

Open your Railway URL and log in as **`admin`** with the generated **`ADMIN_PASSWORD`** from the sonarqube service's Variables tab (the `Aa1!` prefix is part of the password — SonarQube's policy requires upper/lower/digit/special, which a bare generated secret cannot guarantee). The shipped upstream default (`admin`/`admin`) is changed to that generated password automatically on first boot, and authentication is forced on, so projects are private by default. There is no setup wizard.

## Analyze your first project

1. In SonarQube, **Create Project → Manually**, name it, and generate a token when prompted.
2. From your repo (CI or locally), run the scanner against your Railway URL:

   ```bash
   docker run --rm -e SONAR_HOST_URL="https://<your-domain>" \
     -e SONAR_TOKEN="<token>" -v "$PWD:/usr/src" \
     sonarsource/sonar-scanner-cli
   ```

   with a `sonar-project.properties` containing at least `sonar.projectKey=<key>` and `sonar.sources=.`
3. Watch the background task finish in the UI; issues, measures and the quality gate appear on the project page.

## Configuration

| Variable | Value | Notes |
|---|---|---|
| `ADMIN_PASSWORD` | generated | Seeded as the `admin` account password on first boot; read it from the sonarqube Variables tab. Changing the variable later does not change the account password — change it in SonarQube (My Account → Security). |
| `RAILWAY_HEALTHCHECK_TIMEOUT_SEC` | `1800` | First boot takes several minutes; keep 1800 or the first deployment fails its healthcheck (Railway default is 300). |
| `PG_HOST` / `PG_PASSWORD` | auto-wired | Postgres companion over the private network; the JDBC URL is composed at boot. |
| `SONAR_ES_BOOTSTRAP_CHECKS_DISABLE` | `true` (baked) | Railway containers cannot set the host `vm.max_map_count` the embedded search engine normally demands; this is upstream's documented escape hatch. |
| `SONAR_TELEMETRY_ENABLE` | `false` (baked) | No usage telemetry phoned home. |
| `PORT` | injected | Mapped to `SONAR_WEB_PORT` at boot; never hardcode it. |

Upstream `SONAR_*` settings (JVM heap via `SONAR_WEB_JAVAOPTS` / `SONAR_CE_JAVAOPTS` / `SONAR_SEARCH_JAVAOPTS`, LDAP/SAML in paid editions, webhooks, quality profiles) are configured in the SonarQube UI or as additional service variables; see the [SonarQube docs](https://docs.sonarsource.com/sonarqube-community-build/).

## Notes

- **Memory:** three JVMs (web, compute engine, embedded search) plus Postgres. Upstream minimum is 2 GB RAM for SonarQube alone — Hobby plan or above, expect ~2 GB resident at rest.
- **One replica:** SonarQube Community Build is not horizontally scalable; keep the sonarqube service at exactly one replica.
- **Backups:** back up the Postgres volume and the sonarqube `/data` volume together; the search index in `/data` can be rebuilt from the database by deleting `/data/data/es*` while stopped.
- **Upgrades:** the image is digest-pinned. To upgrade, point the Dockerfile at a newer Community Build digest and redeploy; SonarQube migrates the database on boot (take a backup first, and note the maintenance page while it migrates).
- Community Build is LGPL-3.0. Branch/PR analysis and some languages are Developer Edition features upstream; this template ships the free Community Build.

Screenshot: SonarSource (upstream product page). Upstream: [SonarSource/sonarqube](https://github.com/SonarSource/sonarqube) · [docs.sonarsource.com](https://docs.sonarsource.com/sonarqube-community-build/) · LGPL-3.0.
