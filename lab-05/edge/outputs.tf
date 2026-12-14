output "network" {
  description = "The shared network each environment's proxy joins. The envs default to this name."
  value       = docker_network.edge.name
}
