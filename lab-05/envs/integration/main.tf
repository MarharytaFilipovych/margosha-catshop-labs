terraform {
  required_version = ">= 1.6"
  required_providers {
    docker = { source = "kreuzwerker/docker", version = "~> 3.0" }
  }
}

provider "docker" {
  host = var.docker_host
}

module "app" {
  source = "../../modules/stack"

  env          = "integration"
  image        = var.image
  network      = var.network
  db_password  = var.db_password
  app_secret   = var.app_secret
  cat_greeting = var.cat_greeting
}

output "container" {
  value = module.app.container
}

output "apps" {
  value = module.app.apps
}

output "config_hash" {
  value = module.app.config_hash
}
