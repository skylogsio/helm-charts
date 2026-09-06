# Skylogs Helm Chart (native)

A from-scratch chart for [Skylogs](https://github.com/skylogsio/skylogs) with
its own templates — no external chart dependencies.

## Architecture

```
                        Ingress (skylogs.example.com)
                                   |
                     Service: <release>-frontend :80
                                   |
                          [ frontend / Next.js ]
                                   | BASE_URL
                     Service: <release>-backend :80
                                   |
              +--------------- backend pod ----------------+
              |  [nginx :80]  --fastcgi-->  [php-fpm :9000] |
              |        \___ shared emptyDir /var/www/html __/
              +---------------------------------------------+
                       |                        |
        Service: <release>-mongodb :27017   <release>-redis :6379
              [ MongoDB StatefulSet+PVC ]   [ Redis Deployment ]

   [ horizon ]  [ crontab ]  — backend image, DEPLOY_TYPE env, shared env Secret
   [ sentinel ] — watchdog, config.yaml from ConfigMap, Service :9191
```

Design decisions vs docker-compose:

- `skylogs-back` + `nginx_back` are one pod (nginx sidecar). The shared
  `skylogs_back` volume becomes a pod-local `emptyDir`; `fastcgi_pass` is
  `127.0.0.1:9000`.
- One shared Secret (`<release>-env`) carries the Laravel env; backend,
  horizon and crontab consume it via `envFrom`. Deployments carry a checksum
  annotation, so changing config/secrets rolls the pods automatically (no
  Reloader needed).
- MongoDB is a single-replica StatefulSet with a volumeClaimTemplate and a
  headless Service. Redis keeps its `requirepass` in a mounted `redis.conf`
  (from a Secret) rather than in container args, so the password isn't
  visible in the pod spec.
- Optional migration Job (`migrations.enabled`) runs as a Helm hook
  (post-install, pre-upgrade).
- All names derive from the release (`skylogs.fullname`), so multiple
  releases can coexist in one namespace.

## Install

```bash
helm lint ./skylogs
helm template test ./skylogs | less   # inspect rendered manifests

helm install skylogs ./skylogs \
  --namespace skylogs --create-namespace \
  -f my-values.yaml
```

Minimal `my-values.yaml`:

```yaml
config:
  appUrl: https://skylogs.qcluster.org/api
  frontendUrl: https://skylogs.qcluster.org
  nextauthUrl: https://skylogs.qcluster.org

secrets:
  dbPassword: "<strong password>"
  redisPassword: "<strong password>"
  jwtSecret: "<openssl rand -hex 32>"
  nextauthSecret: "<openssl rand -base64 32>"

backend:
  image:
    tag: latest               # IMAGE_TAG_BACK
frontend:
  image:
    tag: latest               # IMAGE_TAG_FRONT
  ingress:
    className: nginx
    host: skylogs.qcluster.org
    # tls:
    #   - secretName: skylogs-tls
    #     hosts: [skylogs.qcluster.org]

# Sentinel is disabled by default (mirrors docker-compose's `multizone`
# profile). Enable only for cross-zone federation, with a real config:
# sentinel:
#   enabled: true
#   image:
#     tag: latest             # IMAGE_TAG_SENTINEL
#   env:
#     MAIN_SKYLOGS_HEARTBEAT_URL: http://<primary-site>/heartbeat
#     ALERT_WEBHOOK_URL: http://<primary-site>/internal/alerts/sentinel
#   config: |
#     # contents of apps/sentinel/config.yaml
```

Keep secret values out of git (separate values file, `helm secrets`,
SOPS, or `secrets.existingSecret` pointing at a Secret managed by
external-secrets / sealed-secrets).

## Common operations

External MongoDB / Redis:

```yaml
mongodb:
  enabled: false
externalMongodb:
  host: mongo.example.internal
redis:
  enabled: false
externalRedis:
  host: redis.example.internal
```

Custom nginx vhost (paste your `apps/backend/nginx.conf`, keep
`fastcgi_pass 127.0.0.1:9000`):

```yaml
backend:
  nginx:
    serverConfig: |
      server {
        ...
      }
```

Enable migrations if the image entrypoint doesn't run them:

```yaml
migrations:
  enabled: true
  # command defaults to: cd /opt/skylogs-api && php artisan migrate --force
```

## Things to verify for your environment

1. Whether `DEPLOY_TYPE=web` in your api image already runs
   `php artisan migrate` — if yes, leave `migrations.enabled=false`.
2. The path assumption in `migrations.command` (`/opt/skylogs-api`).
3. Sentinel's heartbeat/webhook URLs (`skylogs-core:8080` from compose does
   not exist here — point at the real primary site).
4. Resource requests/limits — all empty by default; set them before
   production.
5. MongoDB backups. A single-node StatefulSet mirrors compose but has no
   HA — for production consider the MongoDB Community Operator or a managed
   database and set `mongodb.enabled=false`.
