terraform {
  required_version = ">= 1.6.0"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "docker" {
  host = var.docker_host
}

resource "random_password" "db" {
  count   = var.db_password == null ? 1 : 0
  length  = 24
  special = true
}

locals {
  db_password = var.db_password != null ? var.db_password : random_password.db[0].result
}

resource "docker_network" "stack" {
  name = "${var.name}-net"
}

resource "docker_volume" "db" {
  name = "${var.name}-db-volume"
}

resource "docker_image" "postgres" {
  name         = "postgres:16-alpine"
  keep_locally = true
}

resource "docker_image" "nginx" {
  name         = "nginx:1.27-alpine"
  keep_locally = true
}

resource "docker_container" "db" {
  image = docker_image.postgres.image_id
  name  = "${var.name}-db"

  volumes {
    volume_name    = docker_volume.db.name
    container_path = "/var/lib/postgresql/data"
  }

  networks_advanced {
    name = docker_network.stack.name
  }

  env = [
    "POSTGRES_DB=catshop",
    "POSTGRES_USER=catshop",
    "POSTGRES_PASSWORD=${local.db_password}"
  ]

  healthcheck {
    test     = ["CMD-SHELL", "pg_isready -U catshop -d catshop"]
    interval = "3s"
    timeout  = "3s"
    retries  = 20
  }
}

resource "docker_container" "web" {
  count    = var.replicas
  image    = docker_image.nginx.image_id
  hostname = "web-${count.index}"
  name     = "${var.name}-web-${count.index}"

  networks_advanced {
    name = docker_network.stack.name
  }

  upload {
    file = "/etc/nginx/conf.d/default.conf"
    content = templatefile("${path.module}/web.conf.tftpl", {
      name     = var.name
      web_port = var.web_port
    })
  }
}

resource "docker_container" "proxy" {
  name  = "${var.name}-proxy"
  image = docker_image.nginx.image_id

  networks_advanced {
    name = docker_network.stack.name
  }

  ports {
    internal = var.internal_port
    external = var.port
    ip       = var.bind_ip
  }

  upload {
    file = "/etc/nginx/conf.d/default.conf"
    content = templatefile("${path.module}/nginx.conf.tftpl", {
      backends      = docker_container.web[*].name
      web_port      = var.web_port
      internal_port = var.internal_port
    })
  }
}