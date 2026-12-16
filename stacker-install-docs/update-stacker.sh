#!/usr/bin/env bash
set -Eeuo pipefail

# Stacker Native Platform Update Script
#
# Updates only the Stacker control-plane application container.
#
# Safety behaviour:
#   - captures the immutable pre-update image ID
#   - backs up PostgreSQL, environment, and Dokploy metadata
#   - verifies container health, restart stability, and HTTPS status
#   - automatically recreates Stacker from the previous image if verification fails
#   - never stops PostgreSQL, Redis, Traefik, managed workloads, or Docker volumes
#
# Usage:
#   STACKER_DOMAIN=stacker.proniit.com bash stacker-install-docs/update-stacker.sh

STACKER_IMAGE="${STACKER_IMAGE:-ghcr.io/zoharkiaav/stacker/stacker:latest}"
STACKER_CONTAINER="${STACKER_CONTAINER:-stacker}"
STACKER_DOMAIN="${STACKER_DOMAIN:-stacker.proniit.com}"
ENV_FILE="${ENV_FILE:-/etc/stacker/stacker.env}"
DOKPLOY_DIR="${DOKPLOY_DIR:-/etc/dokploy}"
NETWORK_NAME="${NETWORK_NAME:-dokploy-network}"
STACKER_VOLUME="${STACKER_VOLUME:-stacker-app-data}"
BACKUP_ROOT="${BACKUP_ROOT:-/root/stacker-update-backups}"

HEALTH_ATTEMPTS="${HEALTH_ATTEMPTS:-60}"
HEALTH_INTERVAL_SECONDS="${HEALTH_INTERVAL_SECONDS:-5}"
HTTPS_TIMEOUT_SECONDS="${HTTPS_TIMEOUT_SECONDS:-30}"

STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="${BACKUP_ROOT}/${STAMP}"
FAILED_CONTAINER="${STACKER_CONTAINER}-failed-${STAMP}"

PREVIOUS_IMAGE_ID=""
PREVIOUS_CONFIG_IMAGE=""
UPDATE_STARTED="false"
ROLLBACK_STARTED="false"
ROLLBACK_SUCCEEDED="false"

log_section() {
    echo
    echo "== $1 =="
}

container_exists() {
    docker inspect "$1" >/dev/null 2>&1
}

image_exists() {
    docker image inspect "$1" >/dev/null 2>&1
}

get_health() {
    docker inspect "$1" \
        --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}'
}

get_running() {
    docker inspect "$1" \
        --format '{{.State.Running}}'
}

get_restart_count() {
    docker inspect "$1" \
        --format '{{.RestartCount}}'
}

create_stacker_container() {
    local image_reference="$1"

    docker run -d \
        --name "$STACKER_CONTAINER" \
        --network "$NETWORK_NAME" \
        --restart unless-stopped \
        --env-file "$ENV_FILE" \
        --mount "type=volume,src=${STACKER_VOLUME},dst=/app/data" \
        --mount "type=bind,src=${DOKPLOY_DIR},dst=/etc/dokploy" \
        --mount 'type=bind,src=/var/run/docker.sock,dst=/var/run/docker.sock' \
        "$image_reference" >/dev/null
}

wait_for_healthy() {
    local container_name="$1"
    local attempt
    local running
    local health
    local restarts

    for attempt in $(seq 1 "$HEALTH_ATTEMPTS"); do
        if ! container_exists "$container_name"; then
            echo "Container disappeared: $container_name" >&2
            return 1
        fi

        running="$(get_running "$container_name")"
        health="$(get_health "$container_name")"
        restarts="$(get_restart_count "$container_name")"

        echo "Attempt ${attempt}/${HEALTH_ATTEMPTS}: running=${running} health=${health} restarts=${restarts}"

        if [ "$running" != "true" ]; then
            echo "Container is not running: $container_name" >&2
            return 1
        fi

        if [ "$restarts" -gt 0 ]; then
            echo "Container entered a restart loop: restarts=${restarts}" >&2
            return 1
        fi

        if [ "$health" = "healthy" ]; then
            return 0
        fi

        if [ "$health" = "unhealthy" ]; then
            echo "Container reported unhealthy status." >&2
            return 1
        fi

        sleep "$HEALTH_INTERVAL_SECONDS"
    done

    echo "Container did not become healthy within the allowed attempts." >&2
    return 1
}

verify_https() {
    local status

    status="$(
        curl \
            --silent \
            --show-error \
            --output /dev/null \
            --write-out '%{http_code}' \
            --max-time "$HTTPS_TIMEOUT_SECONDS" \
            "https://${STACKER_DOMAIN}/"
    )"

    echo "HTTPS status: $status"

    if [ "$status" != "200" ]; then
        echo "Expected HTTPS 200 but received: $status" >&2
        return 1
    fi
}

verify_logs() {
    local fatal_count

    fatal_count="$(
        docker logs \
            --since 15m \
            "$STACKER_CONTAINER" 2>&1 |
        grep -Ec \
            'Failed to start the Dokploy server|Migration failed|DrizzleQueryError|PostgresError' ||
        true
    )"

    echo "Fatal application/database diagnostics: $fatal_count"

    if [ "$fatal_count" -ne 0 ]; then
        echo "Fatal diagnostics were found in Stacker logs." >&2
        return 1
    fi
}

verify_stacker() {
    log_section "Waiting for Stacker health"

    wait_for_healthy "$STACKER_CONTAINER"

    log_section "Verifying HTTPS"

    verify_https

    log_section "Checking Stacker logs"

    verify_logs
}

rollback_stacker() {
    local rollback_health
    local rollback_https

    if [ "$ROLLBACK_STARTED" = "true" ]; then
        return 1
    fi

    ROLLBACK_STARTED="true"

    log_section "Automatic Stacker rollback"

    echo "Previous image ID: $PREVIOUS_IMAGE_ID"
    echo "Failed container name: $FAILED_CONTAINER"
    echo "Backup: $BACKUP_DIR"

    if [ -z "$PREVIOUS_IMAGE_ID" ]; then
        echo "Previous image ID was not captured; automatic rollback is unavailable." >&2
        return 1
    fi

    if ! image_exists "$PREVIOUS_IMAGE_ID"; then
        echo "Previous image is unavailable locally: $PREVIOUS_IMAGE_ID" >&2
        return 1
    fi

    if container_exists "$FAILED_CONTAINER"; then
        echo "Reserved failed-container name already exists: $FAILED_CONTAINER" >&2
        return 1
    fi

    if container_exists "$STACKER_CONTAINER"; then
        docker update \
            --restart no \
            "$STACKER_CONTAINER" >/dev/null 2>&1 || true

        docker stop \
            --time 30 \
            "$STACKER_CONTAINER" >/dev/null 2>&1 || true

        docker rename \
            "$STACKER_CONTAINER" \
            "$FAILED_CONTAINER"
    fi

    create_stacker_container "$PREVIOUS_IMAGE_ID"

    if ! wait_for_healthy "$STACKER_CONTAINER"; then
        echo "Rollback container did not become healthy." >&2
        docker logs --tail 250 "$STACKER_CONTAINER" >&2 || true
        return 1
    fi

    rollback_health="$(get_health "$STACKER_CONTAINER")"

    rollback_https="$(
        curl \
            --silent \
            --show-error \
            --output /dev/null \
            --write-out '%{http_code}' \
            --max-time "$HTTPS_TIMEOUT_SECONDS" \
            "https://${STACKER_DOMAIN}/" ||
        true
    )"

    echo "Rollback health: $rollback_health"
    echo "Rollback HTTPS status: $rollback_https"

    if [ "$rollback_health" != "healthy" ]; then
        return 1
    fi

    if [ "$rollback_https" != "200" ]; then
        return 1
    fi

    ROLLBACK_SUCCEEDED="true"

    echo "Automatic rollback succeeded."
    echo "Failed update container retained as: $FAILED_CONTAINER"
    echo "Database restored: No"
    echo "Managed workloads stopped: No"
}

handle_error() {
    local exit_code=$?

    trap - ERR

    echo
    echo "ERROR: Stacker update failed with status ${exit_code}."

    if [ "$UPDATE_STARTED" = "true" ]; then
        if rollback_stacker; then
            echo "Stacker was automatically restored to the previous image."
        else
            echo "CRITICAL: Automatic rollback did not complete successfully." >&2
        fi
    else
        echo "Update replacement had not started; rollback was not required."
    fi

    echo "Backup saved at: ${BACKUP_DIR}"

    exit "$exit_code"
}

trap handle_error ERR

echo "== Stacker update =="
echo "Image:  ${STACKER_IMAGE}"
echo "Domain: ${STACKER_DOMAIN}"
echo "Backup: ${BACKUP_DIR}"
echo

if [ "$(id -u)" != "0" ]; then
    echo "ERROR: Run as root."
    exit 1
fi

for command_name in docker curl ss; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        echo "ERROR: Required command is unavailable: $command_name"
        exit 1
    fi
done

if [ ! -f "$ENV_FILE" ]; then
    echo "ERROR: env file missing: $ENV_FILE"
    exit 1
fi

if [ ! -d "$DOKPLOY_DIR" ]; then
    echo "ERROR: persistent config directory missing: $DOKPLOY_DIR"
    exit 1
fi

if ! container_exists "$STACKER_CONTAINER"; then
    echo "ERROR: Current Stacker container was not found: $STACKER_CONTAINER"
    exit 1
fi

if ! docker network inspect "$NETWORK_NAME" >/dev/null 2>&1; then
    echo "ERROR: Docker network is unavailable: $NETWORK_NAME"
    exit 1
fi

if ! docker volume inspect "$STACKER_VOLUME" >/dev/null 2>&1; then
    echo "ERROR: Docker volume is unavailable: $STACKER_VOLUME"
    exit 1
fi

PREVIOUS_IMAGE_ID="$(
    docker inspect "$STACKER_CONTAINER" \
        --format '{{.Image}}'
)"

PREVIOUS_CONFIG_IMAGE="$(
    docker inspect "$STACKER_CONTAINER" \
        --format '{{.Config.Image}}'
)"

if [ -z "$PREVIOUS_IMAGE_ID" ]; then
    echo "ERROR: Could not capture the current immutable image ID."
    exit 1
fi

if ! image_exists "$PREVIOUS_IMAGE_ID"; then
    echo "ERROR: Current image is unavailable locally: $PREVIOUS_IMAGE_ID"
    exit 1
fi

CURRENT_HEALTH="$(get_health "$STACKER_CONTAINER")"

if [ "$CURRENT_HEALTH" != "healthy" ]; then
    echo "ERROR: Current Stacker is not healthy: $CURRENT_HEALTH"
    exit 1
fi

echo "Current image ID: $PREVIOUS_IMAGE_ID"
echo "Current configured image: $PREVIOUS_CONFIG_IMAGE"
echo "Current health: $CURRENT_HEALTH"

log_section "Loading environment"

set -a
. "$ENV_FILE"
set +a

if [ -z "${POSTGRES_USER:-}" ] ||
   [ -z "${POSTGRES_DB:-}" ] ||
   [ -z "${POSTGRES_PASSWORD:-}" ]; then
    echo "ERROR: POSTGRES_USER, POSTGRES_DB, or POSTGRES_PASSWORD missing from env."
    exit 1
fi

log_section "Current state before update"

docker ps -a \
    --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' |
grep -E 'stacker|traefik|dokploy' ||
true

log_section "Creating backup directory"

mkdir -p "$BACKUP_DIR"

log_section "Saving current container and platform state"

docker inspect "$STACKER_CONTAINER" \
    > "$BACKUP_DIR/stacker-container-before.json"

docker image inspect "$PREVIOUS_IMAGE_ID" \
    > "$BACKUP_DIR/stacker-image-before.json"

docker ps -a \
    --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' \
    > "$BACKUP_DIR/containers-before.txt"

docker service ls \
    > "$BACKUP_DIR/services-before.txt" 2>&1 ||
true

docker network ls \
    > "$BACKUP_DIR/networks-before.txt"

docker volume ls \
    > "$BACKUP_DIR/volumes-before.txt"

printf '%s\n' "$PREVIOUS_IMAGE_ID" \
    > "$BACKUP_DIR/previous-image-id.txt"

printf '%s\n' "$PREVIOUS_CONFIG_IMAGE" \
    > "$BACKUP_DIR/previous-config-image.txt"

log_section "Backing up environment and Dokploy metadata"

cp -a /etc/stacker "$BACKUP_DIR/stacker-env"
cp -a "$DOKPLOY_DIR" "$BACKUP_DIR/dokploy-config"

log_section "Backing up Stacker database"

PG_CONTAINER="$(
    docker ps \
        --filter 'name=dokploy-postgres' \
        --format '{{.Names}}' |
    head -n 1 ||
    true
)"

if [ -z "$PG_CONTAINER" ]; then
    echo "ERROR: Could not find running dokploy-postgres task/container."
    docker service ps dokploy-postgres 2>/dev/null || true
    exit 1
fi

docker exec \
    -e "PGPASSWORD=$POSTGRES_PASSWORD" \
    "$PG_CONTAINER" \
    pg_dump \
        -U "$POSTGRES_USER" \
        -d "$POSTGRES_DB" \
    > "$BACKUP_DIR/stacker-database.sql"

if [ ! -s "$BACKUP_DIR/stacker-database.sql" ]; then
    echo "ERROR: Database backup is missing or empty."
    exit 1
fi

ls -lh "$BACKUP_DIR/stacker-database.sql"

log_section "Pulling latest Stacker image"

docker pull "$STACKER_IMAGE"

NEW_IMAGE_ID="$(
    docker image inspect "$STACKER_IMAGE" \
        --format '{{.Id}}'
)"

if [ -z "$NEW_IMAGE_ID" ]; then
    echo "ERROR: Could not resolve the pulled image ID."
    exit 1
fi

echo "Pulled image ID: $NEW_IMAGE_ID"

if [ "$NEW_IMAGE_ID" = "$PREVIOUS_IMAGE_ID" ]; then
    echo "No image change detected. The current container already uses this image."
    echo "Backup saved at: $BACKUP_DIR"
    echo "Stacker URL: https://${STACKER_DOMAIN}"
    exit 0
fi

UPDATE_STARTED="true"

log_section "Replacing Stacker application container"

docker update \
    --restart no \
    "$STACKER_CONTAINER" >/dev/null

docker stop \
    --time 30 \
    "$STACKER_CONTAINER" >/dev/null

docker rm \
    "$STACKER_CONTAINER" >/dev/null

create_stacker_container "$STACKER_IMAGE"

verify_stacker

trap - ERR

log_section "Verification: containers"

docker ps -a \
    --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' |
grep -E 'stacker|traefik|dokploy' ||
true

log_section "Verification: public ports"

ss -tulnp |
grep -E ':80 |:443 |:3000 ' ||
true

log_section "Recent Stacker logs"

docker logs \
    --tail 200 \
    "$STACKER_CONTAINER"

log_section "Recent Traefik logs"

docker logs \
    --tail 80 \
    dokploy-traefik 2>/dev/null ||
true

log_section "Update complete"

echo "Previous image ID: $PREVIOUS_IMAGE_ID"
echo "Current image ID: $NEW_IMAGE_ID"
echo "Backup saved at: $BACKUP_DIR"
echo "Stacker URL: https://${STACKER_DOMAIN}"
echo "Automatic rollback required: No"
