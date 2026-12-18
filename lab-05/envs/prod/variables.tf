variable "docker_host" {
  description = "Where Docker runs on the server. The catshop-cert step sets it."
  type        = string
}

variable "image" {
  description = "The image to run, by digest. The workflow sets it."
  type        = string
}

variable "network" {
  description = "The shared network the edge made."
  type        = string
  default     = "margosha-catshop-edge-network"
}

variable "db_password" {
  description = "The database password, from the DB_PASSWORD secret of this environment."
  type        = string
  sensitive   = true
}

variable "app_secret" {
  description = "The app secret, from the APP_SECRET secret of this environment."
  type        = string
  sensitive   = true
}

variable "cat_greeting" {
  description = "The greeting text, from the CAT_GREETING variable of this environment."
  type        = string
}
