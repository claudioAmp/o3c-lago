variable "nombre" {
  type        = string
  description = "Nombre del rol."
}

variable "oidc_provider_arn" {
  type        = string
  description = "ARN del proveedor OIDC de GitHub en la cuenta."
}

variable "subs" {
  type        = list(string)
  description = "Valores aceptados del claim sub, por ejemplo repo:ORG/REPO:environment:dev."
}

variable "politicas_gestionadas" {
  type        = list(string)
  default     = []
  description = "ARN de políticas gestionadas de AWS a adjuntar."
}
