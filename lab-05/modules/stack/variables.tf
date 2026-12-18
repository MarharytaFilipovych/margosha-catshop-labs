variable "env" {
  description = "Which environment this is: integration or prod. It is part of every container name."
  type        = string

  validation {
    condition     = contains(["integration", "prod"], var.env)
    error_message = "env is integration or prod."
  }
}

variable "name" {
  type        = string
  description = "The start of every container and network name. The same as in the edge."
  default     = "margosha-catshop"
}

variable "image" {
  description = "The image to run. It must end with a digest (@sha256:...), not a tag."
  type        = string

  validation {
    condition     = can(regex("@sha256:[0-9a-f]{64}$", var.image))
    error_message = "Pin the image by digest. A tag is a pointer somebody can move, and then prod is not what integration verified."
  }
}

variable "network" {
  description = "The shared network the edge made. Only the proxy joins it."
  type        = string
}

variable "replicas" {
  type        = number
  description = "How many copies of the app to run. At least 2."
  default     = 2

  validation {
    condition     = var.replicas >= 2
    error_message = "Two copies at least: /whoami must give two answers."
  }
}

variable "app_port" {
  type        = number
  description = "The port the app listens on inside its container."
  default     = 8080
}

variable "proxy_port" {
  type        = number
  description = "The port the proxy listens on. The edge sends requests to this port."
  default     = 80
}

variable "db_password" {
  description = "The database password, from the DB_PASSWORD secret."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.db_password) > 0
    error_message = "DB_PASSWORD is empty: set it as a secret on this GitHub Environment."
  }
}

variable "app_secret" {
  description = "The app secret, from the APP_SECRET secret."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.app_secret) > 0
    error_message = "APP_SECRET is empty: set it as a secret on this GitHub Environment."
  }
}

variable "cat_greeting" {
  description = "The greeting text, from the CAT_GREETING variable. Not a secret."
  type        = string
}
