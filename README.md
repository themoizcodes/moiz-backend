# moiz-backend

Taskboard API (Node.js, Express, MySQL). Jenkins builds it into a Docker image and runs it on the backend EC2.

## Run locally

Needs Docker and a MySQL 8 server.

```bash
docker build -t moiz-backend .
docker run --rm -p 5000:5000 --env-file .env moiz-backend
curl localhost:5000/api/health
```

## Environment variables

| Name | Purpose |
|---|---|
| `DB_HOST` | MySQL host (RDS address in DEV) |
| `DB_PORT` | Defaults to 3306 |
| `DB_NAME` | Defaults to `taskboard` |
| `DB_USER` | MySQL user |
| `DB_PASSWORD` | Required, no default |
| `DB_SSL` | Set to `Amazon RDS` to connect to RDS over TLS |
| `DB_ALLOW_PUBLIC_KEY` | Set to `true` for a local MySQL without TLS, never for RDS |
| `PORT` | API port, defaults to 5000 |

The app creates its database and table at startup, so there is no migration step.

## Pipeline

A push to `main` runs the `Jenkinsfile`: test, build, deploy over SSH, health check. The infra pipeline must have run first.

Jenkins credentials: `app-ssh-key`, `db-username`, `db-password`. The server IP and DB host are looked up in AWS through the Jenkins instance role.
