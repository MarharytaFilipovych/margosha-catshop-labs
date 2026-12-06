output "url" {
  description = "Public URL of the stack."
  value       = "https://grizik.tech/${var.github_login}/"
}

output "db_password" {
  description = "Database password that is also stored in the state."
  value       = local.db_password
  sensitive   = true
}