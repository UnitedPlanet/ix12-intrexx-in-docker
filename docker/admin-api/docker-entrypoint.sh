#!/bin/bash

set -eu

CACERTS_PATH=/tmp/admin-api/cfg/${CACERTS_FILE}
# Provide certificate
[ -f ${CACERTS_PATH} ] && echo "Custom cacerts file found. Using it, instead of default." && cp ${CACERTS_PATH} /opt/intrexx/admin-api/cfg/cacerts

# Create certificate
[ -z "${CACERTS_SAN_LIST}" ] || echo "creating certificate from CACERTS_SAN_LIST: \"${CACERTS_SAN_LIST}\"" && /opt/intrexx/admin-api/bin/linux/createcertificate.sh -i --san ${CACERTS_SAN_LIST}

ADMIN_API_YAML="/opt/intrexx/admin-api/cfg/admin-api.yaml"

# Compose supplies the portal login password independently of Intrexx portal creation.
# Keep direct environment configuration working for existing standalone containers.
if [ -f /run/secrets/portal-admin-password ]; then
    PORTAL_ADMIN_PW="$(cat /run/secrets/portal-admin-password)"
fi

if [ "${PORTAL_ADMIN_PW}" = "NONE" ]; then
    export PORTAL_ADMIN_PW=""
fi

# Escape the password for the double-quoted YAML value in the template.
PORTAL_ADMIN_PW=${PORTAL_ADMIN_PW//\\/\\\\}
PORTAL_ADMIN_PW=${PORTAL_ADMIN_PW//\"/\\\"}
PORTAL_ADMIN_PW=${PORTAL_ADMIN_PW//$'\n'/\\n}
PORTAL_ADMIN_PW=${PORTAL_ADMIN_PW//$'\r'/\\r}
PORTAL_ADMIN_PW=${PORTAL_ADMIN_PW//$'\t'/\\t}
export PORTAL_ADMIN_PW

envsubst < ${ADMIN_API_YAML}.template > ${ADMIN_API_YAML}

unset PORTAL_ADMIN_PW
unset CACERTS_PW
unset IAA_SECRET
unset IAA_PW

# Run additional init scripts
if test -d /docker-entrypoint.d/; then
  for entrypoint in /docker-entrypoint.d/*.sh; do
    test -r "$entrypoint" && . "$entrypoint"
  done
  unset entrypoint
fi

# Start the admin-api
exec /opt/intrexx/admin-api/bin/linux/admin-api.sh
