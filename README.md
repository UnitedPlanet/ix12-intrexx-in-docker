# Intrexx Docker Compose (example)

This repository provides a Docker Compose example for running an Intrexx Server and optionally the Intrexx Administration API in Docker. It is designed so that exactly one portal can run in a single deployment and also includes instructions for building the required Docker images.

The provided configuration demonstrates one possible technical approach for running Intrexx 12 with Docker Compose. It is intended as a starting point and must be reviewed and adapted as necessary for the target environment.

The Intrexx Server deployment behaves as follows:

1. If the deployment is started for the first time, an empty portal (blank portal) is created.
2. Alternatively, a portal export can be imported during the first startup. The export must be provided as a ZIP file.
3. When the portal is restarted after it has already been initialized, the portal version is checked to ensure it matches the Intrexx version. If it does not, it is patched before it is started. The patch process is only supported when the portal version is lower than the Intrexx version contained in the image.

> [!WARNING]
> This deployment is provided as an **example only**. It is not a reference architecture, a general production recommendation, or a substitute for the official Intrexx documentation or the documentation of any third-party components used.
>
> Operation, security, backup, monitoring, updates, and compliance with internal or external requirements remain the responsibility of the operator. No warranty or liability is provided regarding functionality, security, or suitability for production use.


# Table of Contents

- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Access](#access)
- [Repository structure](#repository-structure)
- [Local customizations and Git](#local-customizations-and-git)
- [Intrexx version](#intrexx-version)
- [Third-Party Component Versions](#third-party-component-versions)
- [Rootful vs Rootless](#rootful-vs-rootless)
- [Optional software](#optional-software-inside-the-intrexx-image)
- [Operating modes](#operating-modes)
- [Portal import](#portal-import)
- [Data storage](#data-storage)
- [Intrexx Administration API](#intrexx-administration-api)
- [Environment variables](#environment-variables)
- [Cleanup](#docker-disk-usage--cleanup)
- [Updates and Migrations](#updates-and-migrations)

# Prerequisites

Docker Engine and **Docker Compose 2.20.0 or later** (`docker compose`) are required for the supplied setup, which uses [`include`](https://docs.docker.com/reference/compose-file/include/).

**Docker Compose 2.24.4 or later** is required only when using the optional override example under [Secret files](#secret-files), which uses [`!override`](https://docs.docker.com/reference/compose-file/merge/#replace-value).

Check your installed Compose version with:

```bash
docker compose version
```

# Quick Start

## 1. Create configuration

```bash
cp compose.yaml.example compose.yaml
cp .env.example .env
```

## 2. Set administrator password

For Intrexx 12.3.0 and above, set your initial administrator password in `.env` (at least 12 characters for the blank template):

```env
IX_ADMIN_PASSWORD='PleaseProvideASecurePassword'
```

Keep the supplied `IX_ADMIN_GUID` and `IX_ADMIN_PASSWORD_ENABLED` values for the blank template. Intrexx 12.2.0 and below retains the previous empty initial password. For an imported portal, see [Portal import](#portal-import); for a password file, see [Secret files](#secret-files).

## 3. Build the image

The Intrexx image must be built locally:

```bash
docker compose build intrexx
```
The built image is tagged as follows: `intrexx:${IX_VERSION}-${INTREXX_TARGET}`


## 4. Start the deployment
Without any further configuration, you can now start an Intrexx standalone deployment with an empty Intrexx portal. For additional configuration options, see below.

```bash
docker compose up -d
```
# Access
There are two ways to connect to the portal. End users access it via a browser, while developers connect via the Intrexx Portal Manager to make changes to the portal.
## Via Browser
In a standard local Docker Compose deployment, web access is provided via:
```text
http://localhost:1337
```
## Via Intrexx Portal Manager
The Intrexx Portal Manager can access the portal via `localhost:IX_REST_HOST_PORT`. The environment variable is defined in the `.env` file (the default value is 8101). You need to download the Portal Manager first.

For further information see Intrexx Help Center: [How to connect to your portal](https://help.intrexx.com/intrexx/steady/en-us/Content/OH/portal/portal-connect-to-your-portal.html).
# Repository structure
```text
.
├── compose.yaml.example
├── compose.admin-api.yaml
├── compose.base.yaml
├── compose.bind.yaml
├── compose.distributed.yaml
├── compose.migration.yaml
├── README.md
├── .env.example
├── .dockerignore
├── .gitignore
├── docker/
│   └── <service>
├── services/
│   └── <service>
└── runtime/
    └── <service>
```

## Docker Compose setup
This project uses a modular Docker Compose setup.

The `compose.yaml` file acts as an entrypoint and includes other Compose files depending on the desired setup. You can enable or disable features by modifying the included files. This allows using Docker Compose without any further configuration.

As an alternative to using include statements, the Compose files to be used can also be specified via `docker compose -f <file.yaml> -f ...`. Another option is to use the environment variable [COMPOSE_FILE](https://docs.docker.com/compose/how-tos/environment-variables/envvars/#compose_file).

Here's a quick overview of the available compose files. For more details, see the documentation below.
| File                          | Purpose                                                                                                                                                | When to use                                                                                    |
| ----------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------- |
| `compose.yaml`                | Entry point, includes other Compose files                                                                                                              | Always                                                                                         |
| `compose.base.yaml`           | Core services (intrexx, db, solr and zookeeper)                                                                                                        | Always included                                                                                |
| `compose.admin-api.yaml`      | Adds the admin-api service, see [Intrexx Administration API](#intrexx-administration-api)                                                              | When the Administration API is needed                                                          |
| `compose.bind.yaml`           | Overrides the portal volume with a bind mount, see [Bind mount alternative for the portal directory](#bind-mount-alternative-for-the-portal-directory) | If the portal directory should be bind mounted to a dedicated directory on the host system     |
| `compose.distributed.yaml`    | Adds/extends services for distributed deployment, see [Operating modes](#operating-modes)                                                              | If horizontal scaling is needed                                                                |
| `compose.migration.yaml`      | Makes volumes compatible with the old ones in intrexx-in-docker, see [Volume migration](#volume-migration)                                             | Quick start with new Compose setup migrating from the old one (not intended for long-term use) |

### Additional configuration
Many things can be controlled using environment variables. For a complete list of available variables, see [Environment variables](#environment-variables) and `.env.example`.

### Secret files

By default, Compose reads the initial portal password from `IX_ADMIN_PASSWORD` and the Admin API's portal login password from `PORTAL_ADMIN_PW`. To supply files instead, create your own `compose.secrets.yaml` next to `compose.base.yaml`:

```yaml
secrets:
  ix-admin-password: !override
    file: ${IX_ADMIN_PASSWORD_FILE:?Set IX_ADMIN_PASSWORD_FILE in .env}
  # Include this entry only when compose.admin-api.yaml is enabled.
  portal-admin-password: !override
    file: ${PORTAL_ADMIN_PASSWORD_FILE:?Set PORTAL_ADMIN_PASSWORD_FILE in .env}
```

Keep only the entries you want to override. `!override` replaces the environment-based secret definition; `:?` requires a non-empty path. Set the corresponding paths in `.env` and create the files with plain text passwords:

```env
IX_ADMIN_PASSWORD_FILE=./runtime/intrexx/admin-password.txt
PORTAL_ADMIN_PASSWORD_FILE=./runtime/admin-api/portal-admin-password.txt
```

Add your override last in the same include's `path` list in `compose.yaml`, keeping your other enabled files:

```yaml
include:
  - path:
      - compose.base.yaml
      # - compose.admin-api.yaml
      - compose.secrets.yaml
```

File sources replace the corresponding password environment variables. `IX_ADMIN_PASSWORD_ENABLED` still controls initial password assignment; the Admin API always needs the current password of its portal user. For an empty portal password, put `NONE` in the Admin API password file. Trailing newlines are removed when that file is read.

Relative paths are resolved from the directory containing `compose.base.yaml`. Keep password files out of version control; see [Local customizations and Git](#local-customizations-and-git). Overrides apply to existing secrets, not ordinary password environment variables.

## Meaning of the directories
The `docker` directory contains Docker-specific build resources for the respective service.

The `services` directory contains service-specific build resources.

The `runtime` directory contains service-specific runtime resources.

# Local customizations and Git

To keep custom overrides, scripts, or password files local, add their paths to Git's local exclude file. These rules are not committed and do not change the shared `.gitignore`. Find the file with:

```bash
git rev-parse --git-path info/exclude
```

In a regular checkout this is `.git/info/exclude`. It uses `.gitignore` syntax; add only the paths you use:

```gitignore
/compose.custom.yaml
/compose.secrets.yaml
/runtime/intrexx/admin-password.txt
/runtime/admin-api/portal-admin-password.txt
```

Rules affect only untracked files. Files later versioned at the same paths are tracked normally. Ignore rules do not protect secrets or hide changes to tracked files, and `git add -f` can bypass them.

# Intrexx version
The environment variable `IX_VERSION` defines which Intrexx version will be installed into the Docker image during the build.

You can specify any version available [here](https://update.intrexx.com/intrexx/) starting from 12.1.0.20250519.17e48e4. The default value is `latest` but it is recommended to use an explicit version like this:

Example `.env` configuration:
```env
IX_VERSION=12.2.0.20260623.f60193c
```

# Third-Party Component Versions
The versions of third-party components referenced in this example, including PostgreSQL, Apache Solr, and Apache ZooKeeper, are part of the tested sample configuration and are provided solely to ensure that the example remains reproducible and functional.

These versions do not constitute a general recommendation or requirement for production environments. Before deploying alternative versions, compatibility with Intrexx must be verified and the documentation of the respective third-party components should be consulted.

# Rootful vs Rootless
The Compose setup supports building and running both rootful and rootless images of the Intrexx Server and the Intrexx Administration API, allowing you to choose between maximum compatibility and enhanced security depending on your environment.

> [!WARNING]
> Once a portal has been initialized in one of the two modes, it cannot be easily switched to the other mode.
## Rootful (Default)
The service runs as root.

Example `.env` configuration (enable Administration API line if needed):
```env
INTREXX_TARGET=rootful
...
# ADMIN_API_TARGET=rootful
```

## Rootless
The service runs as non-root user.

Example `.env` configuration (enable Administration API lines if needed):
```env
INTREXX_TARGET=rootless
INTREXX_USER_UID=1000
INTREXX_USER_GID=1000
...
# ADMIN_API_TARGET=rootless
# ADMIN_API_USER_UID=1000
# ADMIN_API_USER_GID=1000
```

# Optional software inside the Intrexx image
During the build, additional software can be installed if desired.

Example `.env` configuration:
```env
INSTALL_IMAGEMAGICK=true
INSTALL_LIBREOFFICE=false
```

## ImageMagick

Intrexx can use ImageMagick to scale images.
For configuration refer to Intrexx Help Center: [Image scaling with ImageMagick](https://help.intrexx.com/intrexx/steady/en-us/Content/OH/application-scale-images.html)

## LibreOffice

Intrexx can use LibreOffice to generate documents.
For configuration refer to Intrexx Help Center: [Generate documents](https://help.intrexx.com/intrexx/steady/en-us/Content/OH/application-document-engine.html)

# Operating modes

The Intrexx Server runtime provides the two operating modes standalone and distributed.
## Standalone (default)
Single Intrexx instance

```bash
docker compose up -d
```
Example `compose.yaml` configuration:

```compose.yaml
include:
  - path:
      - compose.base.yaml
```
For reverse proxy configuration refer to Intrexx Help Center: [Configure NGINX](https://help.intrexx.com/intrexx/steady/en-us/Content/OH/deploy/nginx/deploy-configure-nginx.html)

## Distributed (horizontal scaling)

Intrexx can also be scaled horizontally by launching multiple instances of the `intrexx` service (distributed mode). In this example, load balancing is handled by Traefik.

Example `.env` configuration:
```env
IX_DEPLOY_MODE=replicated
IX_DEPLOY_REPLICATIONS=3
IX_WEBCONNECTOR_HOST_PORT=1338-1340
IX_REST_HOST_PORT=8101-8103
IX_ODATA_HOST_PORT=9090-9092
IX_DISTRIBUTED_NODELIST="ix12-intrexx-in-docker-intrexx-1,ix12-intrexx-in-docker-intrexx-2,ix12-intrexx-in-docker-intrexx-3"
...
TRAEFIK_VERSION=v3.6
```
Example `compose.yaml` configuration:

```compose.yaml
include:
  - path:
      - compose.base.yaml
      - compose.distributed.yaml
```

# Portal import
A portal is always created the first time the deployment is started. By default, the portal is empty. However, a portal can also be imported from a provided export. To do this, a portal export ZIP file must be placed in the directory defined below:

```text
./runtime/intrexx/import/
```

Afterwards, the name of the ZIP file must be defined in the `.env` file.

Example `.env` configuration:
```env
IX_PORTAL_ZIP_NAME=myportal.zip
```
> [!WARNING]
> The export must be from an Intrexx installation with the same operating mode (standalone/distributed) as the deployment into which it is to be imported.

## For Intrexx 12.3.0 and above

### Importing a portal from a template

When importing a portal from a template, you can set the required password by looking up the template's `portal-builder.yaml` in the export's base directory. The `portal-builder.yaml` contains a GUID denoting the user for which a password has to be set plus the minimum password length:

```yaml
passwordRequired:
  userName: Administrator
  userGuid: 7312F993D0DA4CECCA9AE5A9D865BE142DE413EA
  passwordLength: 12
```

The user GUID and the password can be placed in the `IX_ADMIN_GUID` and `IX_ADMIN_PASSWORD` variables in the `.env` file as follows:

```env
IX_ADMIN_PASSWORD=PleaseProvideASecurePassword
IX_ADMIN_GUID=7312F993D0DA4CECCA9AE5A9D865BE142DE413EA
IX_ADMIN_PASSWORD_ENABLED=true
```

For a password file, use the override described under [Secret files](#secret-files).

### Importing a regular portal export

For a regular portal export, preserve its existing password by setting the following in `.env`:

```env
IX_ADMIN_PASSWORD_ENABLED=false
```

`IX_ADMIN_PASSWORD` and `IX_ADMIN_GUID` are ignored during import. If you enable the Admin API, set `PORTAL_ADMIN_PW` to the existing portal user password.

# Data storage

Docker Compose automatically prefixes volume names with the project name (directory name):

```text
<project-name>_<volume-name>
```

Example for the database volume:

```text
ix12-intrexx-in-docker_db-data
```

Used volumes:

| Volume Name         | Description                                                                   |
|---------------------|------------------------------------------------------------------------------ |
| `portal-data`       | Persists `/opt/intrexx/org` of the `intrexx` service if no bind mount is used |
| `intrexx-cfg`       | Persists `/opt/intrexx/cfg` of the `intrexx` service                          |
| `db-data`           | Persists `/var/lib/postgresql` of the db service                              |
| `solr-data`         | Persists `/var/solr` of the solr service                                      |
| `zookeeper-data`    | Persists `/data` of the zookeeper service                                     |
| `zookeeper-datalog` | Persists `/datalog` of the zookeeper service                                  |
| `admin-api-cfg`     | Persists `/opt/intrexx/admin-api/cfg` of the admin-api service                |


## Bind mount alternative for the portal directory

The directory where the portal is stored can alternatively be defined as a bind mount.

Example `.env` configuration:

```env
IX_PORTAL_DIR_HOST=./runtime/intrexx/org
```

Example `compose.yaml` configuration:

```compose.yaml
include:
  - path:
      - compose.base.yaml
      - compose.bind.yaml
```

# Intrexx Administration API
The Intrexx Administration API can be used to configure an Intrexx portal via REST, see Intrexx Help Center for more information: [Intrexx Administration API](https://help.intrexx.com/intrexx/steady/en-us/Content/OH/api-administration/api-admin-startpage.html).

It is possible to run the Administration API in its own Docker container. The container can be deployed as part of the Docker Compose setup with all other Intrexx services. Alternatively, it can be operated independently of the rest of the Intrexx deployment. The connection to the portal is configured via environment variables.

> [!NOTE]
> If the admin-api service is to be deployed independently of the Intrexx deployment, the dependency on the intrexx service must be removed from `compose.admin-api.yaml`:
```compose.admin-api.yaml
services:
  admin-api:
  ...
    #depends_on:
    #  intrexx:
    #    condition: service_healthy
```
> [!NOTE]
> The endpoints starting with `/portals` and `/templates` do not work within a Docker deployment!

## Build the image
To build the image, you must first specify whether it should be rootless or rootful, see [Rootful vs Rootless](#rootful-vs-rootless). You also need to specify the Intrexx version, see [Intrexx version](#intrexx-version).

Example `compose.yaml` configuration:
```compose.yaml
include:
  - path:
      # The compose.base.yaml is optional, the admin-api can also be built and started without all the other services
      - compose.base.yaml
      - compose.admin-api.yaml
```

```bash
docker compose build admin-api
```

## Run the service
Before the service can be started, further configuration is required. First the host port of the API and the connection to the portal to be managed must be defined. In addition either a Java keystore containing a valid certificate for the host must be provided under `./runtime/admin-api/cfg`. The name of the file and the corresponding password must be specified via `CUSTOM_CACERTS_FILE` and `CUSTOM_CACERTS_PW`.
Alternatively, a self-signed certificate can be generated at startup. To do this, the corresponding subject alternative names must be specified via `CACERTS_SAN_LIST`.

Set `PORTAL_ADMIN_PW` to the current password of `PORTAL_ADMIN_USER` in the portal. For a new template portal, use the initial password; for an imported portal, use its existing password. This is independent of `IX_ADMIN_PASSWORD_ENABLED`. Use `NONE` for an empty password. The Admin API's own user password is configured separately with `IAA_PW`.

Compose supplies the portal login password through its own secret. For a file source, see [Secret files](#secret-files). Standalone containers still accept `PORTAL_ADMIN_PW` directly; a mounted secret takes precedence.

Example `.env` configuration (see full list of variables in [Environment variables](#administration-api-runtime)):
```.env
ADMIN_API_HOST_PORT=4242
PORTAL_API_PORT=8101
PORTAL_ADMIN_PW=PleaseProvideASecurePassword

# either
# CUSTOM_CACERTS_FILE=cacerts
# CUSTOM_CACERTS_PW=changeit
# or
# CACERTS_SAN_LIST="dns:www.example.org ip:198.51.100.12 ip:127.0.0.1"
```
```bash
docker compose up -d
```

# Environment variables
The services can be configured using various environment variables.

## Configurable via `.env` file
All of the following environment variables can be defined in the `.env` file. They are referenced in the respective Compose files and therefore directly affect the deployment.

### General
| Variable              | Description                                             | Default   | Notes                                                                                                                      |
| --------------------- |------------------------------------ | ----------------- |--------------------------------------------------------------------------------------------------------------------------- |
| `IX_VERSION`          | Intrexx version to be built and run | see .env.example  | See [update.intrexx.com](https://update.intrexx.com/intrexx/) for available versions starting from 12.1.0.20250519.17e48e4 |

### Intrexx build

| Variable              | Description                            | Default   | Notes                                  |
| --------------------- |--------------------------------------- | --------- |--------------------------------------- |
| `INTREXX_TARGET`      | Build target (`rootful` or `rootless`) | `rootful` | Controls container user model          |
| `INTREXX_USER_UID`    | UID for rootless container             | `1000`    | Only used if `INTREXX_TARGET=rootless` |
| `INTREXX_USER_GID`    | GID for rootless container             | `1000`    | Only used if `INTREXX_TARGET=rootless` |
| `INSTALL_IMAGEMAGICK` | Install ImageMagick                    | `true`    | Optional dependency                    |
| `INSTALL_LIBREOFFICE` | Install LibreOffice                    | `false`   | Optional dependency                    |

### Intrexx runtime

| Variable                    | Description                               | Default                                    | Notes                                                               |
| --------------------------- | ----------------------------------------- | ------------------------------------------ | ------------------------------------------------------------------- |
| `IX_PORTAL_NAME`            | Name of the portal                        | `portal`                                   |                                                                     |
| `IX_DB_NAME`                | Database name                             | `ixportal`                                 |                                                                     |
| `IX_DB_CREATE`              | Create database                           | `true`                                     |                                                                     |
| `IX_PORTAL_BASE_URL`        | Base URL of the portal                    | `http://localhost:1337/`                   | Changes in distributed mode                                         |
| `IX_PORTAL_DIR_HOST`        | Host path for portal directory            | -                                          | Only used with bind mount setup                                     |
| `IX_PORTAL_ZIP_NAME`        | Custom portal ZIP file to be imported     | -                                          | Must exist in import directory                                      |
| `IX_ADMIN_PASSWORD`         | Administrator password                    | `PleaseProvideASecurePassword`             | Only for Intrexx 12.3.0 and above                                   |
| `IX_ADMIN_GUID`             | User GUID to set the password for         | `7312F993D0DA4CECCA9AE5A9D865BE142DE413EA` | User must exist in the template                                     |
| `IX_ADMIN_PASSWORD_ENABLED` | Enable setting the administrator password | `true`                                     | Must be set to `true` to use `IX_ADMIN_PASSWORD` or the secret file |
| `IX_WEBCONNECTOR_HOST_PORT` | Web connector publish host port           | `1337`                                     | Differs in distributed mode                                         |
| `IX_REST_HOST_PORT`         | REST API publish host port                | `8101`                                     | Differs in distributed mode                                         |
| `IX_ODATA_HOST_PORT`        | OData publish host port                   | `9090`                                     | Differs in distributed mode                                         |
| `IX_DEPLOY_MODE`            | Deployment mode                           | `global`                                   | `replicated` in distributed mode                                    |
| `IX_DEPLOY_REPLICATIONS`    | Number of replicas                        | `1`                                        | Required in distributed mode                                        |
| `IX_DISTRIBUTED_NODELIST`   | List of cluster nodes                     | -                                          | Required for distributed mode                                       |

### PostgreSQL

| Variable      | Description              | Default          | Notes           |
| ------------- | ------------------------ | ---------------- | --------------- |
| `PG_VERSION`  | PostgreSQL image version | see .env.example |                 |
| `PG_USER`     | Database user            | `postgres`       |                 |
| `PG_PASSWORD` | Database password        | `postgres`       | Must be changed |

### Solr

| Variable        | Description            | Default                                                     | Notes           |
| --------------- | ---------------------- |------------------------------------------------------------ | --------------- |
| `SOLR_VERSION`  | Version of Apache Solr | see .env.example                                            |                 |
| `SOLR_OPTS`     | JVM options            | `-XX:-UseLargePages -Dsolr.jetty.request.header.size=65535` |                 |
| `SOLR_USER`     | Solr user              | `solr`                                                      |                 |
| `SOLR_PASSWORD` | Solr password          | `SolrRocks`                                                 | Must be changed |
| `SOLR_PATH`     | Context path           | empty                                                       |                 |

### ZooKeeper

| Variable            | Description                 | Default          |
| ------------------- | --------------------------- | ---------------- |
| `ZOOKEEPER_VERSION` | Version of Apache ZooKeeper | see .env.example |

### Administration API build

| Variable             | Description                            | Default   | Notes                      |
| -------------------- |--------------------------------------- | --------- | -------------------------- |
| `ADMIN_API_TARGET`   | Build target (`rootful` or `rootless`) | `rootful` |                            |
| `ADMIN_API_USER_UID` | UID for rootless container             | `1000`    | Only used in rootless mode |
| `ADMIN_API_USER_GID` | GID for rootless container             | `1000`    | Only used in rootless mode |

### Administration API runtime

| Variable              | Description                                                  | Default             | Notes                                                         |
| --------------------- | ------------------------------------------------------------ | ------------------- |-------------------------------------------------------------- |
| `ADMIN_API_HOST_PORT` | Admin API publish host port                                  | `4242`              |                                                               |
| `PORTAL_API_PORT`     | The port of the portal's REST API.                           | `8101`              | Within Docker Compose the docker internal port should be used |
| `PORTAL_HOST`         | The portal hostname                                          | `intrexx`           | Within Docker Compose the service name should be used         |
| `PORTAL_NAME`         | The name of the portal to administer.                        | `${IX_PORTAL_NAME}` | Defaults value is `portal`                                    |
| `PORTAL_API_SCHEME`   | Scheme the Admin API uses to connect to the portal.          | `http`              |                                                               |
| `PORTAL_ADMIN_USER`   | The portal's Administrator user name.                        | `Administrator`     |                                                               |
| `PORTAL_ADMIN_PW`     | Current password of the portal's Administrator user, supplied through the `portal-admin-password` secret. | - | Required with the Admin API unless a file override is used. Use `NONE` for an empty password; independent of `IX_ADMIN_PASSWORD_ENABLED`. |
| `IAA_USER`            | Administrator user of the Intrexx Admin API.                 | `iaa-admin`         |                                                               |
| `IAA_PW`              | Password of the Administrator user of the Intrexx Admin API. | `P4$$w0rD`          | Must be changed                                               |
| `IAA_DEBUG_MODE`      | Debug mode                                                   | `false`             |                                                               |
| `IAA_SECRET`          | Secret used to encode the JWTs.                              | `changeit`          | Must be changed                                               |
| `IAA_USE_SSL`         | Enable SSL                                                   | `true`              |                                                               |
| `IAA_LICENSE`         | License key for IAA                                          | `NONE`              |                                                               |

### Administration API certificates

| Variable              | Description                      | Default                                               | Notes           |
| --------------------- | -------------------------------- | ----------------------------------------------------- | --------------- |
| `CACERTS_SAN_LIST`    | SAN list for self-signed cert    | `dns:www.example.org ip:198.51.100.12 ip:127.0.0.1`   |                 |
| `CUSTOM_CACERTS_FILE` | Custom keystore file             | `cacerts`                                             |                 |
| `CUSTOM_CACERTS_PW`   | Password of custom keystore file | `changeit`                                            | Must be changed |

### Traefik

| Variable          | Description     | Default          | Notes                         |
|------------------ | --------------- |----------------- |------------------------------ |
| `TRAEFIK_VERSION` | Traefik version | see .env.example | Only used in distributed mode |

## Additional environment variables
The built Intrexx server image provides additional runtime environment variables. These are not included in the `.env` file, so if you want to use them, you'll need to modify the relevant Compose files.

### Tomcat headers
| Variable                                          | Default standalone | Default distributed |
|-------------------------------------------------- | ------------------ |-------------------- |
| `TOMCAT_SEC_HEADER_XUSER`                         | deny               | deny                |
| `TOMCAT_SEC_HEADER_XDOMAIN`                       | deny               | deny                |
| `TOMCAT_SEC_HEADER_XKRBTICKET`                    | deny               | deny                |
| `TOMCAT_SEC_HEADER_XACCOUNTNAME`                  | deny               | allow               |
| `TOMCAT_SEC_HEADER_XFORWARDEDFOR`                 | deny               | allow               |
| `TOMCAT_SEC_HEADER_FORWARDED`                     | deny               | allow               |
| `TOMCAT_SEC_HEADER_XREALIP`                       | deny               | allow               |
| `TOMCAT_SEC_HEADER_XFORWARDEDHOST`                | deny               | allow               |
| `TOMCAT_SEC_HEADER_XFORWARDEDPROTO`               | deny               | allow               |
| `TOMCAT_SEC_HEADER_XORIGINALURL`                  | deny               | allow               |
| `TOMCAT_SEC_HEADER_RECEIVEONNONLOOPBACKINTERFACE` | false              | true                |

### MISC
| Variable             | Description                                                                                | Default |
| -------------------- | ------------------------------------------------------------------------------------------ | ------- |
| `SOLR_SASL_DISABLED` | If Solr is run without SASL, this parameter adjusts the Intrexx search client accordingly. | true    |

# Docker Disk Usage & Cleanup
Docker can take up a lot of disk space over time. This should be checked regularly. If in doubt, you should clean it up.
## Check disk usage

```bash
docker system df # docker disk usage
docker buildx du # buildx disk usage
```

## Remove unused images

```bash
docker image prune -a
```

## Remove build cache

```bash
docker buildx prune
```

## Full cleanup
This removes **all unused data including volumes**

```bash
docker system prune -a --volumes
```

# Updates and Migrations
Always create complete backups of all relevant data and configuration files before performing updates or migrations. It is strongly recommended to test the procedure in a non-production environment before applying it to a production deployment.

Database migrations in particular may lead to data loss if performed incorrectly. Ensure that you follow the official documentation of the respective third-party components and adapt the procedure to the requirements of your environment.

## Update to a new Intrexx version
To update Intrexx and the other services to a newer version follow these steps:
1. Stop the deployment
2. Get the latest changes of this repository
3. Compare the `.env.example` with your `.env` file
4. Specify the new Intrexx version in your `.env` file
5. Build the necessary Intrexx images. **Caution: The existing images will be overwritten if you didn't change the value of `IX_VERSION`!**
6. If necessary pull new image versions of the other services. **Carefully review the changelogs for the services before performing this step!**
7. Start the deployment

```bash
docker compose down # 1.
git pull # 2.
docker compose build intrexx admin-api # 5.
docker compose pull # 6.
docker compose up -d # 7.
```

## Migration from previous deployment (`intrexx-in-docker`)

The new Docker Compose deployment includes a few changes that may require a manual migration of an existing deployment. Further details are provided below.

In addition, it must be ensured that all customized values, such as passwords, are correctly specified in the `.env` file.

### PostgreSQL 18+ – Important change

This example now uses PostgreSQL version 18 or later. The old example used version 16.

> [!CAUTION]
> With version 18, PostgreSQL introduced a breaking change in its Docker images: The internal data directory inside the container has changed from `/var/lib/postgresql/data` to `/var/lib/postgresql/<version>/docker`, see also: [Change PGDATA in 18+](https://github.com/docker-library/postgres/pull/1259)

#### Impact on volume migration

Even if you reuse or copy Docker volumes PostgreSQL internally uses a different subdirectory (`PGDATA`).

Result:

* the database may appear **empty**
* or PostgreSQL may **initialize a new cluster**

> [!TIP]
> Before you migrate your Intrexx deployment to the new Docker Compose example described in this repository, update PostgreSQL in your old deployment to version 18+.

The following steps describe one possible approach for performing a PostgreSQL migration in the context of this example setup. They are based on practical experience and are not a substitute for the official PostgreSQL documentation.

Depending on the existing installation, data, extensions, configuration, and target environment, a different procedure may be required.

Before starting the migration, ensure that a complete and restorable backup is available. The migration procedure should be fully validated in a test environment before being applied to a production environment.

1. Fully export the database cluster (`pg_dumpall`)
2. Stop the intrexx-in-docker deployment
3. Delete the old database volume (just to be safe, you can create a backup before deleting it - this is done in the same way as described in [Volume migration](#volume-migration)).
4. Update the version of PostgreSQL in `.env`
5. Update the target of the database data volume in the old `docker-compose.yml`: change `intrexx-db-data:/var/lib/postgresql/data` to `intrexx-db-data:/var/lib/postgresql`
6. Start the database service with the new PostgreSQL version
7. Import the database export you created earlier
8. Restart the entire deployment and make sure everything is working

### Volume migration

Please note the following changes that affect the volume migration:

* The project name has changed from `intrexx-in-docker` to `ix12-intrexx-in-docker`
* Some volume names were simplified:
    | before                      | now                 |
    | --------------------------- | ------------------- |
    | `intrexx-db-data`           | `db-data`           |
    | `intrexx-zookeeper-data`    | `zookeeper-data`    |
    | `intrexx-zookeeper-datalog` | `zookeeper-datalog` |
    | `intrexx-solr-data`         | `solr-data`         |

> [!IMPORTANT]
> As a result, old named volumes are not reused automatically.

There are different ways to migrate the existing named volumes from the previous example deployment. Two of them are described below.

#### Option 1 – Reuse the old volumes

The quickest way is to continue using the existing old named volumes by explicitly referencing them by name and defining them as external. This has been prepared in `compose.migration.yaml`.

Example `compose.yaml` configuration:
```compose.yaml
include:
  - path:
      - compose.base.yaml
      - compose.migration.yaml
```

> [!CAUTION]
> `compose.migration.yaml` only covers the **default volume naming** of the old `intrexx-in-docker` example.
> If your previous deployment was customized, you must adjust the referenced old volume names manually.

To inspect the existing volumes:

```bash
docker volume ls
```

#### Option 2 – Migrate to the new volume names

This is the cleaner long-term approach.

Docker volumes cannot be renamed directly.
A clean migration therefore means:

1. Create the new volumes with the new names.
2. Copy the data from the old volumes into the new ones.
3. Start the new deployment normally, without `compose.migration.yaml`

##### Create the new volumes and copy the data
The code snippet below provides a basic example of how to prepare the new volumes. The old volumes remain unchanged. Make sure to initialize the variables with the correct values for your environment!

> [!NOTE]
>The Docker Compose project name usually matches the folder name. In some cases, it may differ from the folder name. For example, when the `COMPOSE_PROJECT_NAME` environment variable is used.

```bash
#!/bin/bash

# Basic example script without validation or error handling!

set -euo pipefail

OLD_PROJECT_NAME="intrexx-in-docker"
NEW_PROJECT_NAME="ix12-intrexx-in-docker"

function migrate_volume() {
    local old_volume_name="$1"
    local new_volume_name="$2"

    docker volume create \
        --name "${NEW_PROJECT_NAME}_${new_volume_name}" \
        --label com.docker.compose.project=${NEW_PROJECT_NAME} \
        --label com.docker.compose.volume=${new_volume_name}

    docker run --rm \
        -v "${OLD_PROJECT_NAME}_${old_volume_name}:/from" \
        -v "${NEW_PROJECT_NAME}_${new_volume_name}:/to" \
        alpine sh -c "cp -a /from/. /to"
}

# migrate_volume <old_volume_name> <new_volume_name>
migrate_volume "portal-data" "portal-data"
migrate_volume "intrexx-cfg" "intrexx-cfg"
migrate_volume "intrexx-db-data" "db-data"
migrate_volume "intrexx-solr-data" "solr-data"
migrate_volume "intrexx-zookeeper-data" "zookeeper-data"
migrate_volume "intrexx-zookeeper-datalog" "zookeeper-datalog"
```

### Other changes

#### Clear separation of responsibilities

The portal directory is located within a named volume or a bind mount (like before). The zipped portal, which can be imported optionally, must now be stored in the directory:

```bash
./runtime/intrexx/import/
```
 Previously, this was flexible. For example, it could also be stored in the bind-mounted directory for the portal directory.

As a result, the `IX_PORTAL_ZIP_MNTPT` environment variable has been removed.

No migration should be necessary for existing deployments, as the ZIP file is only relevant during the very first startup.

#### Removed host port mappings

The ports of the services db, solr and zookeeper are no longer published to the host system, because it is not necessary for the operation of the Docker Compose deployment described here.

Host port mappings can be easily reconfigured by creating a file named `compose.<override>.yaml` and including it in the `compose.yaml` file.

#### Removed NGINX example

The NGINX example for the standalone deployment has been removed. A link to the instructions on how to configure a page is provided above.

Like the host port mappings, this can also be reconfigured via an additional `compose.<override>.yaml` file if needed.
