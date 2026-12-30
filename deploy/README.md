# Deployment

Every push to `main` is tested, packaged and sent to the server, which keeps the previous version and goes back to it when the new one does not start (`.github/workflows/ci.yml`).

Once, on the server:

1. Copy `docker-compose.yml` and `receive.sh` to `/opt/tuneiq`, and make `.env` there with `ADDRESS=` and the public address, or without it when a web server in front handles HTTPS.
2. Add the public half of a new SSH key to `/root/.ssh/authorized_keys`, limited to the one command: `restrict,command="/opt/tuneiq/receive.sh" ssh-ed25519 ...`

In the GitHub repository: the secrets `DEPLOY_KEY` (the private half), `DEPLOY_HOST` and `DEPLOY_HOST_KEY` (a line for `known_hosts`), and the variable `DEPLOY` set to `on`.

By hand: `deploy/pack.sh | ssh root@server /opt/tuneiq/receive.sh $(git rev-parse HEAD)`

`Limit.java` counts requests by address. Behind a web server every visitor has the same one until `server.forward-headers-strategy=native` is set.
