variable "docker_host" {
  type        = string
  description = "Where Docker runs on the server. The catshop-cert step sets it."
}

variable "name" {
  type        = string
  description = "The start of every container and network name. The same as in the envs."
  default     = "margosha-catshop"
}

variable "port" {
  type        = number
  description = "The port my space got on the server. The catshop-cert step sets it."
  default     = 8080
}

variable "bind_ip" {
  type        = string
  description = "The IP the front door listens on. Only 127.0.0.1 is allowed."
  default     = "127.0.0.1"

  validation {
    condition     = var.bind_ip == "127.0.0.1"
    error_message = "The front door binds 127.0.0.1 only. Caddy is what faces the internet."
  }
}

variable "internal_port" {
  type        = number
  description = "The port nginx listens on inside the front door and inside each proxy."
  default     = 80
}

variable "envs" {
  type        = list(string)
  description = "The environments the front door sends requests to."
  default     = ["integration", "prod"]
}
