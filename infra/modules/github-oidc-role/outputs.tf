output "arn" {
  value       = aws_iam_role.this.arn
  description = "ARN del rol."
}

output "nombre" {
  value       = aws_iam_role.this.name
  description = "Nombre del rol, para adjuntar políticas propias."
}
