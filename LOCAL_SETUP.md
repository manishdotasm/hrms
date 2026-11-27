# Local Frappe HR setup

This checkout runs HRMS together with Frappe Framework, ERPNext, MariaDB, and
Redis. The Docker setup mounts this repository as the HRMS app, so source edits
are used by the running instance. It follows the upstream `develop` branches.

## Start

Install Docker Engine, Docker Compose v2 or newer, and Git. Then, from the
repository root:

```bash
git submodule update --init --depth 1 --recursive
cp docker/.env.local.example docker/.env.local
# Edit docker/.env.local and choose the database and Administrator passwords.
docker compose --env-file docker/.env.local -f docker/compose.local.yml up -d
docker compose --env-file docker/.env.local -f docker/compose.local.yml logs -f frappe
```

On the machine where this setup was created, `docker/.env.local` already contains
generated passwords. Keep that file private; it is ignored by Git.

The first start downloads dependencies, creates the site, installs the apps, and
builds the frontend. Later starts reuse the existing installation.

Open <http://localhost:8000> or <http://hrms.localhost:8000>. Sign in as
`Administrator` with the `ADMIN_PASSWORD` from `docker/.env.local`. The first
login may open Frappe's company setup wizard.

## Stop and restart

```bash
docker compose --env-file docker/.env.local -f docker/compose.local.yml stop
docker compose --env-file docker/.env.local -f docker/compose.local.yml up -d
```

The database and bench use named Docker volumes. `down` keeps them, while
`down -v` deletes the local site and its data. The web and Socket.IO ports bind
only to `127.0.0.1`.

## Development commands

```bash
# Rebuild frontend assets after JavaScript or CSS changes.
docker compose --env-file docker/.env.local -f docker/compose.local.yml exec frappe bench build --app hrms

# Apply schema changes after updating source.
docker compose --env-file docker/.env.local -f docker/compose.local.yml exec frappe bench --site hrms.localhost migrate

# List installed app versions.
docker compose --env-file docker/.env.local -f docker/compose.local.yml exec frappe bench --site hrms.localhost list-apps
```

The bench image is pinned by digest. Framework and ERPNext are downloaded on the
first start; updates should be coordinated across all three apps. This is a local
development setup.

Dependency download caches use temporary memory-backed storage and are cleared
between setup stages. Allow about 12 GB of free disk space and sufficient RAM or
swap for the first installation, especially when building all upstream frontends.
