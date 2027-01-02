# Deploying on Dokku

## Create app on remote

`ssh` to dokku server.

```bash
./create_app.sh ox
```

## Enable Let's Encrypt

```bash
dokku letsencrypt:enable ox
```

Check it is active:

```bash
dokku letsencrypt:active ox
```

## Check Let's Encrypt auto renew is active

```bash
dokku letsencrypt:cron-job
```

If not active already scheduled:

```bash
dokku letsencrypt:cron-job --add
```

## Push to Git remote

Assuming a remote is properly set. E.g.

```bash
$ git remote -v
oci-tf  dokku@kereru.fingertip.co.nz:ox (fetch)
oci-tf  dokku@kereru.fingertip.co.nz:ox (push)
origin  https://github.com/jcunwin/OxygenTrial.jl.git (fetch)
origin  https://github.com/jcunwin/OxygenTrial.jl.git (push)
```

Deploy using git:

```bash
git push oci-tf main
```

Because there is a `Dockerfile`, the Docker deployment method will be used.

## Set environment variables on Dokku host

Safely set environment variables on the Dokku host, avoiding setting explicitly on the command line to avoid potential logging.

### Using SSH

From the local machine:

```bash
ssh dokku@example-host config:set ox \
  AUTH0_DOMAIN='tenant.eu.auth0.com' \
  AUTH0_CALLBACK_URL='https://oxygen.example.com/auth/callback' \
  AUTH0_CLIENT_ID='...' \
  AUTH0_CLIENT_SECRET='...' \
  AUTH0_LOGOUT_REDIRECT='https://oxygen.example.com/'
```

Doesn't avoid comnmand line!

### On Dokku host

```bash
dokku config:set ox \
  AUTH0_DOMAIN='tenant.eu.auth0.com' \
  AUTH0_CALLBACK_URL='https://oxygen.example.com/auth/callback' \
  AUTH0_CLIENT_ID='...' \
  AUTH0_CLIENT_SECRET='...' \
  AUTH0_LOGOUT_REDIRECT='https://oxygen.example.com/'
```

Doesn't avoid comnmand line!

### Secure host-side option

This pattern asks individually for the relevent values.

Dokku still displays the values in the terminal however.

On the Dokku host:

```bash
read -rsp "Auth0 client secret: " secret; echo
dokku config:set ox --no-restart AUTH0_CLIENT_SECRET="$secret"
unset secret
```

```bash
read -rsp "Auth0 domain: " secret; echo
dokku config:set ox --no-restart AUTH0_DOMAIN="$secret"
unset secret
```

```bash
read -rsp "Auth0 client ID: " secret; echo
dokku config:set ox --no-restart AUTH0_CLIENT_ID="$secret"
unset secret
```

```bash
read -rsp "Auth0 logout redirect: " secret; echo
dokku config:set ox --no-restart AUTH0_LOGOUT_REDIRECT="$secret"
unset secret
```

`https://ox.kereru.fingertip.co.nz/`

```bash
read -rsp "Auth0 callback URL: " secret; echo
dokku config:set ox --no-restart AUTH0_CALLBACK_URL="$secret"
unset secret
```

`https://ox.kereru.fingertip.co.nz/auth/callback`

Explicitly restart app:

```bash
dokku ps:restart ox
```