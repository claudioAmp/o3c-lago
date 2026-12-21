variable "entorno" {
  type        = string
  description = "dev o prod."

  validation {
    condition     = contains(["dev", "prod"], var.entorno)
    error_message = "El entorno debe ser dev o prod."
  }
}

variable "region" {
  type        = string
  default     = "us-east-1"
  description = "Región de AWS."
}

variable "repo" {
  type        = string
  description = "Repositorio de GitHub en formato ORG/REPO."
}
