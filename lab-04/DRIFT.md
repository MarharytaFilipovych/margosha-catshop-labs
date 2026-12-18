# Drift, and the plan that notices it

The drift was made by the course workflow's `drift_check` step (Run workflow -> apply -> tick **drift**).
I ran it twice. Both times it stopped the **proxy** instead of a web copy.

**Runs**:
- https://github.com/MarharytaFilipovych/margosha-catshop-labs/actions/runs/49108083697
- https://github.com/MarharytaFilipovych/margosha-catshop-labs/actions/runs/49108563873

## What was stopped

```
stopping margosha-catshop-proxy behind Terraform's back
```

The step picks the first running container that is not postgres and has an empty `Ports` column in `docker ps`.
It expects that to be a web copy, but on the course server it picked my proxy both times, although the proxy is the only container with a `ports` block.

## What `plan` printed

```
Terraform will perform the following actions:

  # docker_container.proxy will be created
  + resource "docker_container" "proxy" {
      + attach                                      = false
      + bridge                                      = (known after apply)
      + command                                     = (known after apply)
      + container_logs                              = (known after apply)
      + container_read_refresh_timeout_milliseconds = 15000
      + entrypoint                                  = (known after apply)
      + env                                         = (known after apply)
      + exit_code                                   = (known after apply)
      + hostname                                    = (known after apply)
      + id                                          = (known after apply)
      + image                                       = "sha256:65645c7bb6a0661892a8b03b89d0743208a18dd2f3f17a54ef4b76fb8e2f2a10"
      + init                                        = (known after apply)
      + ipc_mode                                    = (known after apply)
      + log_driver                                  = (known after apply)
      + logs                                        = false
      + memory_reservation                          = 0
      + must_run                                    = true
      + name                                        = "margosha-catshop-proxy"
      + network_data                                = (known after apply)
      + network_mode                                = "bridge"
      + read_only                                   = false
      + remove_volumes                              = true
      + restart                                     = "no"
      + rm                                          = false
      + runtime                                     = (known after apply)
      + security_opts                               = (known after apply)
      + shm_size                                    = (known after apply)
      + start                                       = true
      + stdin_open                                  = false
      + stop_signal                                 = (known after apply)
      + stop_timeout                                = (known after apply)
      + tty                                         = false
      + wait                                        = false
      + wait_timeout                                = 60

      + healthcheck (known after apply)

      + labels (known after apply)

      + networks_advanced {
          + aliases      = []
          + name         = "margosha-catshop-net"
            # (3 unchanged attributes hidden)
        }

      + ports {
          + external = 20008
          + internal = 80
          + ip       = "127.0.0.1"
          + protocol = "tcp"
        }

      + upload {
          + content        = <<-EOT
                upstream catshop {
                    server margosha-catshop-web-0:81 max_fails=1 fail_timeout=5s;
                    server margosha-catshop-web-1:81 max_fails=1 fail_timeout=5s;
                    server margosha-catshop-web-2:81 max_fails=1 fail_timeout=5s;
                }
                
                server {
                    listen 80;
                    add_header X-Served-By $upstream_addr always;
                
                    location / {
                        proxy_pass http://catshop;
                
                        proxy_set_header Host $host;
                        proxy_set_header X-Real-IP $remote_addr;
                        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
                        proxy_set_header X-Forwarded-Proto $scheme;
                
                        proxy_next_upstream error timeout http_502 http_503 http_504;
                        proxy_next_upstream_tries 2;
                
                        proxy_connect_timeout 2s;
                        proxy_read_timeout 5s;
                    }
                }
            EOT
          + executable     = false
          + file           = "/etc/nginx/conf.d/default.conf"
            # (4 unchanged attributes hidden)
        }
    }

Plan: 1 to add, 0 to change, 0 to destroy.
```

Exactly one resource. The network, the volume, the database and the three web copies were not touched.

## What `apply` did

```
Plan: 1 to add, 0 to change, 0 to destroy.
docker_container.proxy: Creating...
docker_container.proxy: Creation complete after 5s [id=10d53a342087ee9f80d0d2a2bf0317946c7edfcb91dec1f4b5cd78b9f31985ee]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

After that `/whoami` successfully answered with `web-0`, `web-1` and `web-2` again.

## What my users saw

I ran a loop on my laptop that called `/health` and `/whoami` every 0.5 s (Kyiv time, UTC+2):

```
14:14:07  health=200  whoami=web-2
14:14:07  health=502  whoami=
...                                 (502 for approximately 17 s)
14:14:24  health=503  whoami=
...                                 (503 for approximately 30 s)
14:14:54  health=200  whoami=web-2
14:14:55  health=200  whoami=web-1
14:14:56  health=200  whoami=web-0
```

So that is about 47 seconds of full outage. Both `502` and `503` came from the course server's front proxy, because my proxy was not there to answer.
`proxy_next_upstream` cannot help here, because it only retries between web copies, and nothing retries around the proxy itself. 
Hence, the proxy is a single point of failure.

## Why Terraform knew

Before every plan Terraform refreshes each resource in the state by asking the Docker API for its real status.
Docker said the proxy was stopped, but a container must be running, so Terraform counted it as missing and planned to create it again.
