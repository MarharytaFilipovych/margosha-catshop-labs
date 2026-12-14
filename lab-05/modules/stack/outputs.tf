output "container" {
  description = "What the edge routes to: this environment's proxy."
  value       = docker_container.proxy.name
}

output "apps" {
  description = "The app copies behind the proxy."
  value       = docker_container.app[*].name
}

output "network" {
  description = "This environment's private network."
  value       = docker_network.private.name
}

output "image" {
  description = "The digest this environment runs."
  value       = var.image
}

output "config_hash" {
  description = "The config hash this environment's /ready will show."
  value = nonsensitive(substr(sha256(jsonencode({
    log_level     = "info"
    cat_greeting  = var.cat_greeting
    cats_per_page = 3
    app_secret    = var.app_secret == "" ? "unset" : substr(sha256(var.app_secret), 0, 12)
    database      = substr(sha256(local.database_url), 0, 12)
  })), 0, 16))
}
