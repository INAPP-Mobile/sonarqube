#!/bin/bash
# SonarQube Railway entrypoint.
#
# 1. Map Railway's injected $PORT onto SONAR_WEB_PORT.
# 2. Compose the JDBC URL from the auto-wired Postgres companion
#    references (PG_HOST / PG_PASSWORD). User/db are baked
#    constants matching the companion image.
# 3. Point data/extensions/logs/temp at the single /data volume
#    via symlinks (one volume per Railway service).
# 4. Wait for Postgres to accept connections so first boot does
#    not crash-loop while the companion initializes.
# 5. Seed in the background once the server reports UP: change the
#    shipped admin/admin password to the generated ADMIN_PASSWORD,
#    enable forceAuthentication (once, marker-gated so a later UI
#    change sticks), and keep the server base URL aligned with
#    the Railway domain on every boot.
set -u

export SONAR_WEB_HOST="0.0.0.0"
export SONAR_WEB_PORT="${PORT:-9000}"
export SONAR_JDBC_URL="jdbc:postgresql://${PG_HOST:-postgres}:5432/sonarqube"
export SONAR_JDBC_USERNAME="sonarqube"
export SONAR_JDBC_PASSWORD="${PG_PASSWORD:-}"
export SONAR_ES_BOOTSTRAP_CHECKS_DISABLE="true"

echo "[railway] entrypoint: port=${SONAR_WEB_PORT} pg_host=${PG_HOST:-postgres}"
mkdir -p /data/data /data/extensions /data/logs /data/temp
for d in data extensions logs temp; do
    if [ ! -L "/opt/sonarqube/$d" ]; then
        rm -rf "/opt/sonarqube/$d"
        ln -s "/data/$d" "/opt/sonarqube/$d"
    fi
done

# Wait for Postgres (private network, IPv6) before starting the JVMs.
for i in $(seq 1 60); do
    if timeout 3 bash -c "exec 3<>/dev/tcp/${PG_HOST:-postgres}/5432" 2>/dev/null; then
        echo "[railway] postgres reachable"
        break
    fi
    sleep 2
done

seed() {
    local base="http://127.0.0.1:${SONAR_WEB_PORT}"
    # Wait for UP (first boot: schema + indexing, several minutes).
    for i in $(seq 1 300); do
        if curl -s "$base/api/system/status" | grep -q '"status":"UP"'; then
            break
        fi
        sleep 5
    done
    if [ -n "${ADMIN_PASSWORD:-}" ] && [ ! -f /data/.railway-seeded ]; then
        curl -s -u "admin:admin" -X POST "$base/api/users/change_password" \
            --data-urlencode "login=admin" \
            --data-urlencode "previousPassword=admin" \
            --data-urlencode "password=${ADMIN_PASSWORD}" >/dev/null
        if curl -s -u "admin:${ADMIN_PASSWORD}" "$base/api/authentication/validate" | grep -q '"valid":true'; then
            curl -s -u "admin:${ADMIN_PASSWORD}" -X POST "$base/api/settings/set" \
                --data-urlencode "key=sonar.forceAuthentication" \
                --data-urlencode "value=true" >/dev/null
            touch /data/.railway-seeded
            echo "[railway] admin password seeded from ADMIN_PASSWORD; forceAuthentication on"
        else
            echo "[railway] WARNING: admin seed did not validate; if this is a fresh install, log in as admin/admin and change it immediately"
        fi
    fi
    if [ -n "${ADMIN_PASSWORD:-}" ] && [ -n "${RAILWAY_PUBLIC_DOMAIN:-}" ]; then
        curl -s -u "admin:${ADMIN_PASSWORD}" -X POST "$base/api/settings/set" \
            --data-urlencode "key=sonar.core.serverBaseURL" \
            --data-urlencode "value=https://${RAILWAY_PUBLIC_DOMAIN}" >/dev/null
    fi
}
seed &

# Embedded Elasticsearch refuses to run as root ("can not run
# elasticsearch as root", proven in e2e), but Railway mounts the
# volume root-owned. Chown the volume dirs once, then drop to the
# upstream sonarqube user (uid 1000) for the JVMs.
if [ "$(stat -c %U /data/data)" != "sonarqube" ]; then
    chown -R sonarqube:root /data/data /data/extensions /data/logs /data/temp
fi
cd /opt/sonarqube
echo "[railway] starting SonarQube as sonarqube user"
exec setpriv --reuid=sonarqube --regid=root --clear-groups /opt/java/openjdk/bin/java -jar lib/sonarqube.jar -Dsonar.log.console=true
