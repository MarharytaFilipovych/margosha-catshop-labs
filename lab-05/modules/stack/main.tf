terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}


locals {
  prefix       = "${var.name}-${var.env}"
  db_host      = "${local.prefix}-db"
  database_url = "postgresql://catshop:${urlencode(var.db_password)}@${local.db_host}:5432/catshop"
}

resource "docker_network" "private" {
  name = "${local.prefix}-net"
}

resource "docker_volume" "db" {
  name = "${local.prefix}-db"
}

resource "docker_image" "postgres" {
  name         = "postgres:16-alpine"
  keep_locally = true
}

resource "docker_image" "nginx" {
  name         = "nginx:1.27-alpine"
  keep_locally = true
}

resource "docker_image" "app" {
  name         = var.image
  keep_locally = true
}

resource "docker_container" "db" {
  name     = local.db_host
  hostname = "db"
  image    = docker_image.postgres.image_id
  restart  = "unless-stopped"

  networks_advanced {
    name = docker_network.private.name
  }

  volumes {
    volume_name    = docker_volume.db.name
    container_path = "/var/lib/postgresql/data"
  }

  env = [
    "POSTGRES_DB=catshop",
    "POSTGRES_USER=catshop",
    "POSTGRES_PASSWORD=${var.db_password}",
  ]

  healthcheck {
    test     = ["CMD-SHELL", "pg_isready -U catshop -d catshop"]
    interval = "3s"
    timeout  = "3s"
    retries  = 20
  }

  wait         = true
  wait_timeout = 60
}

resource "docker_container" "app" {
  count    = var.replicas
  name     = "${local.prefix}-app-${count.index}"
  hostname = "${local.prefix}-app-${count.index}"
  image    = docker_image.app.image_id
  restart  = "unless-stopped"

  networks_advanced {
    name = docker_network.private.name
  }

  env = [
    "APP_ENV=${var.env}",
    "PORT=${var.app_port}",
    "INSTANCE_ID=${var.env}-${count.index}",
    "IMAGE_DIGEST=${var.image}",
    "CAT_GREETING=${var.cat_greeting}",
    "APP_SECRET=${var.app_secret}",
    "DATABASE_URL=${local.database_url}",
  ]

  healthcheck {
    test     = ["CMD", "python", "-c", "import urllib.request;urllib.request.urlopen('http://localhost:${var.app_port}/health')"]
    interval     = "10s"
    retries      = 3
    timeout      = "3s"
    start_period = "5s"
  }

  depends_on = [docker_container.db]
}

resource "docker_container" "proxy" {
  name     = "${local.prefix}-proxy"
  hostname = "${local.prefix}-proxy"
  image    = docker_image.nginx.image_id
  restart  = "unless-stopped"

  networks_advanced {
    name = docker_network.private.name
  }

  networks_advanced {
    name = var.network
  }

  upload {
    file = "/etc/nginx/conf.d/default.conf"
    content = templatefile("${path.module}/nginx.conf.tftpl", {
      backends   = docker_container.app[*].name
      app_port   = var.app_port
      proxy_port = var.proxy_port
    })
  }

  lifecycle {
    replace_triggered_by = [docker_container.app]
  }
}
