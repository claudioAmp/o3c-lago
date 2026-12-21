output "o3c_destino" {
  value       = "s3://${aws_s3_bucket.lago.bucket}"
  description = "Variable O3C_DESTINO del environment de GitHub correspondiente."
}

output "o3c_glue_database" {
  value       = aws_glue_catalog_database.lago.name
  description = "Variable O3C_GLUE_DATABASE del environment de GitHub correspondiente."
}

output "aws_role_arn" {
  value       = module.rol_ingesta.arn
  description = "Variable AWS_ROLE_ARN del environment de GitHub correspondiente."
}
