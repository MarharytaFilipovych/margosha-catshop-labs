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
