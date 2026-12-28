# SonarQube — Railway wrapper
#
# Upstream: SonarSource/sonarqube (LGPL-3.0), 11k+ GitHub stars.
# Continuous code inspection: bugs, vulnerabilities, code smells,
# coverage and quality gates for 30+ languages, fed by CI scanners.
#
# Pin: digest of the official `sonarqube:26.12.0.136340-community`
# image (Community Build). Digest-only FROM (no tag): Railpack fails
# to detect a Dockerfile whose FROM carries both a tag and a digest,
# so the digest-only form is required for redeploys to keep building
# (proven 2026-11-05, TimeTagger).
#
# Why this wrapper exists:
# - SonarQube listens on 9000 by default (SONAR_WEB_PORT). The
#   entrypoint maps Railway's injected $PORT onto it — never
#   hardcode PORT.
# - The embedded Elasticsearch normally refuses to start unless the
#   host kernel has vm.max_map_count >= 262144, which Railway
#   containers cannot set. SONAR_ES_BOOTSTRAP_CHECKS_DISABLE=true
#   (upstream's documented escape hatch) lets it boot; the search
#   index lives on the volume under /data/data.
# - State: PostgreSQL companion (projects, issues, users) plus one
#   /data volume holding data/extensions/logs/temp via symlinks
#   from /opt/sonarqube (Railway allows one volume per service and
#   mounts it root-owned). The entrypoint starts as root to chown
#   the volume, then drops to the upstream sonarqube user — the
#   embedded Elasticsearch refuses to run as root.
# - First boot seeds the admin account: upstream ships admin/admin
#   and forces a change on first login. The entrypoint changes it
#   to the generated ADMIN_PASSWORD (Aa1! + secret(20): SonarQube's
#   password policy requires upper/lower/digit/special, which a bare
#   generated secret cannot guarantee) via the API once the server is
#   UP, turns on forceAuthentication (private by default) and sets
#   the server base URL from the Railway domain. No shared default
#   credential ever stays live.
#
# Healthcheck is "/api/system/status" — unauthenticated. First boot
# (schema creation + search indexing on an empty database) takes
# several minutes, so RAILWAY_HEALTHCHECK_TIMEOUT_SEC=1800 ships as
# a template default; the Railway default of 300s would fail the
# first deployment.
#
# Memory: three JVMs (web, compute engine, embedded search) plus
# Postgres. Upstream minimum is 2 GB RAM for SonarQube alone —
# Hobby plan or above, and expect ~2 GB resident at rest.
# No Docker HEALTHCHECK: Railway's external healthcheckPath is
# the probe.

# sonarqube:26.12.0.136340-community
FROM docker.io/library/sonarqube@sha256:823d10b1fb7b1524c9abd339f13caefbe52a5d1e26f5b3d436099b0aa7e941dc

LABEL org.opencontainers.image.source="https://github.com/INAPP-Mobile/sonarqube"

# Baked defaults (literals would land on the deploy form as
# required fields; only ${{...}} expressions carry into template
# defaults).
ENV SONAR_ES_BOOTSTRAP_CHECKS_DISABLE=true \
    SONAR_TELEMETRY_ENABLE=false

COPY --chmod=755 entrypoint.sh /railway-entrypoint.sh

USER root
EXPOSE 9000

ENTRYPOINT ["/railway-entrypoint.sh"]
