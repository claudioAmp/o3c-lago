variable "region" {
  type        = string
  default     = "us-east-1"
  description = "Región de AWS."
}

variable "repo" {
  type        = string
  description = "Repositorio de GitHub en formato ORG/REPO. Los roles solo confían en este repositorio."
}

variable "alertas_email" {
  type        = list(string)
  description = "Correos que reciben las alertas de presupuesto. Usar un buzón compartido del equipo."
}
