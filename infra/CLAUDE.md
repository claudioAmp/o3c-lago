# infra

Terraform del lago de datos. Se carga además del `CLAUDE.md` de la raíz.

## Reglas

- **Nunca** `terraform apply`, `destroy`, `import` ni `state rm` en local. Se aplica por el pipeline (`infra-apply`). Solo `bootstrap/` lo aplica a mano una persona administradora, una sola vez.
- Comandos locales permitidos: `terraform fmt`, `terraform validate` (con `init -backend=false`).
- Todo recurso de un entorno lleva el prefijo `o3c-<entorno>-` (o `o3c_<entorno>` en Glue). El rol de apply de dev solo tiene permisos sobre `o3c-dev-*`; un recurso sin ese prefijo fallará con AccessDenied en dev.
- Un entorno se elige con `-var-file=../envs/<entorno>.tfvars` y `-backend-config=../envs/<entorno>.backend.hcl`, dentro de `infra/lago/`. No usar workspaces.
- Una fuente nueva casi nunca requiere cambios aquí: el rol de ingesta ya cubre todo el bucket y la base de Glue del entorno.
- Los módulos de `modules/` no deben conocer los entornos ni el nombre del repo: reciben todo por variables.
- Mantener el nombre del repositorio solo en `envs/*.tfvars` y `bootstrap` (la confianza OIDC depende de él).

## Limitaciones conocidas (pendientes)

- El código no se validó con `terraform validate` al generarse. Correrlo antes del primer apply.
- El rol `o3c-dev-tf-apply` puede crear roles `o3c-dev-*` con políticas propias, lo que permitiría escalar privilegios dentro de dev. Mejora pendiente: un permissions boundary.
- El rol `o3c-tf-apply` (prod) usa `AdministratorAccess`; se protege con el environment `infra-prod` (solo `main` y aprobación). Acotarlo cuando el alcance se estabilice.
- El rol `o3c-tf-plan` usa `ReadOnlyAccess`, que incluye leer objetos de S3.
- `.trivyignore` es una primera estimación; ajustarlo con lo que reporte la primera corrida del CI.
