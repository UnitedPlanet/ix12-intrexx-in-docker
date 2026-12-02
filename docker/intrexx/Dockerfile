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
COPY --from=workspace /out/cfg /opt/intrexx/cfg
COPY --from=workspace /out/log /opt/intrexx/log
COPY --from=workspace /out/tmp /opt/intrexx/tmp
COPY --from=workspace /out/xml /opt/intrexx/xml
COPY --from=workspace /out/admin /opt/intrexx/admin
COPY --from=workspace /out/tika /opt/intrexx/tika
COPY --from=workspace /out/lib /opt/intrexx/lib
COPY --from=workspace /out/bin/docker /opt/intrexx/bin/linux
COPY --from=workspace \
     /out/installer/lic* \
     /out/installer/*.properties \
     /opt/intrexx/installer/
COPY --from=workspace /out/orgtempl/update /opt/intrexx/orgtempl/update
COPY --from=workspace /out/orgtempl/blank /opt/intrexx/orgtempl/blank

RUN mkdir -p /opt/intrexx/export && \
    mkdir -p /opt/intrexx/org

# Copy customizations
COPY services/intrexx/cfg/portal/ /opt/intrexx/cfg/portal/
COPY services/intrexx/cfg/initial.cfg /opt/intrexx/cfg/
COPY services/intrexx/cfg/installer/* /opt/intrexx/installer/cfg/

# ----------------------------------------
# Stage: runtime-base
# Purpose: Prepare the final runtime
# ----------------------------------------
FROM debian:trixie-slim AS runtime-base
ARG INSTALL_IMAGEMAGICK=true
ARG INSTALL_LIBREOFFICE=false

ENV JAVA_HOME=/opt/java/openjdk
ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PATH=${JAVA_HOME}/bin:${PATH} \
    DOCKER=true \
    IX_DISTRIBUTED=false \
    IX_DISTRIBUTED_NODELIST=ix12-intrexx-in-docker-intrexx-1,ix12-intrexx-in-docker-intrexx-2,ix12-intrexx-in-docker-intrexx-3 \
    PORTAL_NAME=portal \
    PORTAL_BASE_URL=http://localhost:1337/ \
    IX_ADMIN_GUID=${IX_ADMIN_GUID} \
    IX_ADMIN_PASSWORD_ENABLED=${IX_ADMIN_PASSWORD_ENABLED:-false} \
    DB_HOST=db \
    DB_PORT=5432 \
    DB_NAME=ixportal \
    DB_USER=postgres \
    DB_PASSWORD=postgres \
    DB_CREATE=true \
    SOLR_HOST=solr \
    SOLR_PORT=9983 \
    SOLR_USER=solr \
    SOLR_PASSWORD=SolrRocks \
    SOLR_PATH= \
    TEMPLATE_PATH=/opt/intrexx/orgtempl/blank \
    PORTAL_ZIP_NAME=portal-template.zip \
    TOMCAT_SEC_HEADER_XUSER=deny \
    TOMCAT_SEC_HEADER_XDOMAIN=deny \
    TOMCAT_SEC_HEADER_XKRBTICKET=deny \
    TOMCAT_SEC_HEADER_XACCOUNTNAME=deny \
    TOMCAT_SEC_HEADER_XFORWARDEDFOR=deny \
    TOMCAT_SEC_HEADER_FORWARDED=deny \
    TOMCAT_SEC_HEADER_XREALIP=deny \
    TOMCAT_SEC_HEADER_XFORWARDEDHOST=deny \
    TOMCAT_SEC_HEADER_XFORWARDEDPROTO=deny \
    TOMCAT_SEC_HEADER_XORIGINALURL=deny \
    TOMCAT_SEC_HEADER_RECEIVEONNONLOOPBACKINTERFACE=false

# Copy entrypoint
COPY --chmod=0755 docker/intrexx/docker-entrypoint.d/ /docker-entrypoint.d/
COPY --chmod=0755 docker/intrexx/docker-entrypoint.sh /usr/local/bin/

# Copy JRE
COPY --from=workspace /opt/java /opt/java

# Install additional software
RUN set -eux; \
    apt-get update; \
    packages="gettext-base libarchive-tools"; \
    if [ "${INSTALL_IMAGEMAGICK}" = "true" ]; then \
        packages="${packages} imagemagick librsvg2-bin"; \
    fi; \
    if [ "${INSTALL_LIBREOFFICE}" = "true" ]; then \
        packages="${packages} libreoffice"; \
    fi; \
    apt-get install -y --no-install-recommends ${packages}; \
    rm -rf /var/lib/apt/lists/*

# Portal volume
VOLUME /opt/intrexx/org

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

# Create the log directory (owned by the created user)
RUN mkdir -p /var/log/intrexx && \
    chown ${USER_UID}:${USER_GID} /var/log/intrexx

# Copy the Intrexx resources (owned by the created user)
COPY --from=intrexx-resources --chown=${USER_UID}:${USER_GID} /opt/intrexx /opt/intrexx

WORKDIR /opt/intrexx

USER intrexx

# ----------------------------------------
# Stage: final
# Purpose: Defines rootful as the default build target
# ----------------------------------------
FROM rootful AS final
