# Deployment

Every push to `main` is tested, and when it changes `backend/` or `deploy/`, packaged and sent to the server, which keeps the previous version and goes back to it when the new one does not start (`.github/workflows/ci.yml`). If that failed, start the workflow by hand: it then always updates.

Once, on the server:

1. Copy `docker-compose.yml` and `receive.sh` to `/opt/tuneiq`, and make an empty `.env` there. The container only listens on the server itself, on port 8884.
2. Let the web server handle HTTPS and forward to it. In Apache: `ProxyPass / http://127.0.0.1:8884/ timeout=60 retry=0`, except `/.well-known/`, which the certificate checks need. Without `retry=0` it can refuse visitors for a minute after an update.
3. Add the public half of a new SSH key to `/root/.ssh/authorized_keys`, limited to the one command: `restrict,command="/opt/tuneiq/receive.sh" ssh-ed25519 ...`

In the GitHub repository: the secrets `DEPLOY_KEY` (the private half), `DEPLOY_HOST` and `DEPLOY_HOST_KEY` (a line for `known_hosts`), and the variable `DEPLOY` set to `on`.

By hand: `deploy/pack.sh | ssh root@server /opt/tuneiq/receive.sh $(git rev-parse HEAD)`
