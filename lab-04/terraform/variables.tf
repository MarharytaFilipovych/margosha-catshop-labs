variable "docker_host" {
  type        = string
  description = "Where the Docker daemon listens."
}

variable "name" {
  type        = string
  description = "The prefix for every resource this stack creates."
  default     = "margosha-catshop"
}

variable "port" {
  type        = number
  description = "The host port the proxy publishes on."
  default     = 8080
}

variable "bind_ip" {
  type        = string
  description = "Host IP the proxy binds to."
  default     = "127.0.0.1"
}

variable "db_password" {
  type        = string
  description = "Database password. If you do not provide your own, a random one will be generated instead."
  default     = null
  sensitive   = true
}

variable "replicas" {
  type        = number
  description = "How many copies of the application sit behind the proxy."
  default     = 2

  validation {
    condition     = var.replicas >= 2
    error_message = "One copy is not enough for the redundancy. The required minimum is 2."
  }
}

variable "github_login" {
  type        = string
  description = "The GitHub login is used for the public URL construction."
  default     = "MarharytaFilipovych"
}

variable "web_port" {
  type        = number
  description = "The port the web copies listen on inside their containers."
  default     = 81
}

variable "internal_port" {
  type        = number
  description = "The internal port of the proxy."
  default     = 80
}