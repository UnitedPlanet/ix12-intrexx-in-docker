ARG SETUP_SOURCE=download

# ----------------------------------------
# Stage: base
# Purpose: General configuration for build stages
# ----------------------------------------
FROM debian:trixie-slim AS base
# Make steps fail on error
RUN apt-get update && apt-get install -y bash
SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

RUN apt-get update && apt-get install -y \
        curl gnupg ca-certificates binutils

# ----------------------------------------
# Stage: setup-download
# Purpose: Get Intrexx setup archive from given URL, verify signature and extract it (default)
# ----------------------------------------
FROM base AS setup-download
ARG IX_VERSION=latest
ARG SETUP_ARCHIVE=intrexx-setup.tar.gz
ARG SETUP_DOWNLOAD_URL="https://update.intrexx.com/intrexx/${IX_VERSION}/server/intrexx-setup-linux-amd64.tar.gz"

WORKDIR /verify

# Download Intrexx setup and signature
RUN [[ "${SETUP_DOWNLOAD_URL}" == *.tar.gz ]] || { \
        echo "ERROR: SETUP_DOWNLOAD_URL must end with .tar.gz"; exit 1; \
    } && \
    curl -fsSL "${SETUP_DOWNLOAD_URL}" -o "${SETUP_ARCHIVE}" && \
    curl -fsSL "${SETUP_DOWNLOAD_URL}.asc" -o "${SETUP_ARCHIVE}.asc"

# Verify signature
RUN gpg --receive-keys 8679D1BAA7DFA01ED8C39CF46830D53CA20CE310 && \
    gpg --verify "${SETUP_ARCHIVE}.asc" "${SETUP_ARCHIVE}"

# Extract setup
RUN mkdir /out && \
    tar -xzf ${SETUP_ARCHIVE} -C /out --strip-components=1

# ----------------------------------------
# Stage: setup-local
# Purpose: Get extracted Intrexx setup from local directory
# ----------------------------------------
FROM base AS setup-local
COPY ./services/intrexx/setup/. /out/

# ----------------------------------------
# Stage: workspace
# Purpose: A workspace with the extracted Intrexx setup files and the JRE built using the JDK included in the setup
# ----------------------------------------
FROM setup-${SETUP_SOURCE} AS workspace

WORKDIR /out

RUN JAVA_HOME=java/packaged/linux/amd64; \
    java/packaged/linux/amd64/bin/jlink \
        --strip-debug \
        --no-man-pages \
        --no-header-files \
        --compress=zip-6 \
        --add-modules ALL-MODULE-PATH \
        --output /opt/java/openjdk && \
    mkdir -p /opt/intrexx/java && ln -snf /opt/java/openjdk /opt/intrexx/java/current

# ----------------------------------------
# Stage: intrexx-resources
# Purpose: Prepare /opt/intrexx
# ----------------------------------------
FROM debian:trixie-slim AS intrexx-resources

# Copy necessary Intrexx resources
COPY --from=workspace /out/*.version /opt/intrexx/
COPY --from=workspace /opt/intrexx/java /opt/intrexx/java
COPY --from=workspace /out/admin-api /opt/intrexx/admin-api

# Copy customizations
COPY services/admin-api/cfg/admin-api.yaml.template /opt/intrexx/admin-api/cfg/
COPY --chmod=0755 services/admin-api/bin/linux/admin-api.sh /opt/intrexx/admin-api/bin/linux/
COPY --chmod=0755 services/admin-api/bin/linux/createcertificate.sh /opt/intrexx/admin-api/bin/linux/

# ----------------------------------------
# Stage: runtime-base
# Purpose: Prepare the final runtime
# ----------------------------------------
FROM debian:trixie-slim AS runtime-base

ENV JAVA_HOME=/opt/java/openjdk
ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PATH=${JAVA_HOME}/bin:${PATH} \
    PORTAL_NAME=portal \
    PORTAL_HOST=intrexx \
    PORTAL_API_PORT=8101 \
    PORTAL_API_SCHEME=https \
    PORTAL_ADMIN_USER=Administrator \
    PORTAL_ADMIN_PW=NONE \
    IAA_USER=iaa-admin \
    IAA_PW=P4\$\$w0rD \
    IAA_DEBUG_MODE=false \
    CACERTS_FILE=cacerts \
    CACERTS_PW=changeit \
    IAA_SECRET=changeit \
    IAA_USE_SSL=true \
    IAA_LICENSE=NONE

# Copy entrypoint
COPY --chmod=0755 docker/admin-api/docker-entrypoint.sh /usr/local/bin/
COPY --chmod=0755 docker/admin-api/docker-entrypoint.d /docker-entrypoint.d

# Copy JRE
COPY --from=workspace /opt/java /opt/java

# Install additional software
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends gettext-base; \
    rm -rf /var/lib/apt/lists/*

ENTRYPOINT ["docker-entrypoint.sh"]

# ----------------------------------------
# Stage: rootful
# Purpose: Runtime image running as root user (default).
# ----------------------------------------
FROM runtime-base AS rootful
# Copy the Intrexx resources
COPY --from=intrexx-resources /opt/intrexx /opt/intrexx

# ----------------------------------------
# Stage: rootless
# Purpose: Runtime image running as non-root user.
# ----------------------------------------
FROM runtime-base AS rootless
ARG USER_GID=1000
ARG USER_UID=1000

# Create intrexx user and group
RUN groupadd --gid ${USER_GID} intrexx && \
    useradd --no-log-init --uid ${USER_UID} --gid ${USER_GID} --shell /usr/sbin/nologin --home-dir /opt/intrexx intrexx

# Copy the Intrexx resources (owned by the created user)
COPY --from=intrexx-resources --chown=${USER_UID}:${USER_GID} /opt/intrexx /opt/intrexx

WORKDIR /opt/intrexx

USER intrexx

# ----------------------------------------
# Stage: final
# Purpose: Defines rootful as the default build target
# ----------------------------------------
FROM rootful AS final
