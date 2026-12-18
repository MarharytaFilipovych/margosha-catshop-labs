terraform {
  required_version = ">= 1.6.0"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {
  host = var.docker_host
}

resource "docker_network" "edge" {
  name = "${var.name}-edge-network"
}

resource "docker_image" "nginx" {
  name         = "nginx:1.27-alpine"
  keep_locally = true
}

resource "docker_container" "front_door" {
  name     = "${var.name}-edge"
  hostname = "edge"
  image    = docker_image.nginx.image_id
  restart  = "unless-stopped"

  networks_advanced {
    name = docker_network.edge.name
  }

  ports {
    internal = var.internal_port
    external = var.port
    ip       = var.bind_ip
  }

  upload {
    file = "/etc/nginx/conf.d/default.conf"
    content = templatefile("${path.module}/nginx.conf.tftpl", {
      envs          = var.envs
      name          = var.name
      internal_port = var.internal_port
    })
  }
}
