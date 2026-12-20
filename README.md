![n8n](assets/logo.png)

# Deploy N8N on Scalingo

## Running behind oauth2-proxy (`oauth2` branch)

The `web` process (`scripts/web.sh`) starts n8n on port 8080, then oauth2-proxy on `$PORT` once n8n answers
`/healthz/readiness`. A deployment only goes live if the new container binds `$PORT` within 60 seconds, so the
process exits before binding it, and the deployment fails while the previous containers keep running, when:

- n8n exits or is not ready after `N8N_BOOT_TIMEOUT` seconds (50 by default); a migration that takes longer
  fails the deployment as well;
- `OAUTH2_PROXY_UPSTREAMS` is not `http://127.0.0.1:8080`: any other value makes every request fail with a 502.

## One-click deployment

Run your own N8N instance with one click.

[![Deploy](https://cdn.scalingo.com/deploy/button.svg)](https://my.scalingo.com/deploy?source=https://github.com/Scalingo/n8n-scalingo#master)

## Steps to deploy N8N manually

1. Create an application on Scalingo

```
scalingo create my-n8n
```

2. Add a PostgreSQL for the internal usage of n8n

```
scalingo -a my-n8n addons-add postgresql postgresql-starter-512
```

3. Add some needed configuration for N8N

Tell N8N to listen on the port provided by Scalingo.
```
scalingo -a my-n8n env-set 'N8N_PORT=$PORT'
```

Define an encryption key used to encrypt credentials before storing them in the database.
```
scalingo -a my-n8n env-set 'N8N_ENCRYPTION_KEY=<A RANDOM STRING>'
```

4. Clone this repository

```
git clone https://github.com/Scalingo/n8n-scalingo
```

5. Configure GIT

```
cd n8n-scalingo
scalingo -a my-n8n git-setup
```

6. Deploy the application

```
git push scalingo master
```

