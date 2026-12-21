output "bucket_estado" {
  value       = aws_s3_bucket.estado.bucket
  description = "Bucket de estado: va en infra/envs/*.backend.hcl."
}

output "rol_plan_arn" {
  value       = module.rol_plan.arn
  description = "Variable de repositorio AWS_ROLE_PLAN_ARN."
}

output "rol_apply_dev_arn" {
  value       = module.rol_apply_dev.arn
  description = "Variable AWS_ROLE_APPLY_ARN del environment dev."
}

output "rol_apply_prod_arn" {
  value       = module.rol_apply_prod.arn
  description = "Variable AWS_ROLE_APPLY_ARN del environment infra-prod."
}
