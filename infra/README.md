# infra

Terraform del lago de datos. Ver `../docs/repositorios-y-branching.md` para el modelo de despliegue.

```
bootstrap/   Base de la cuenta AWS: bucket de estado, proveedor OIDC, roles de los pipelines
             de infraestructura y presupuesto. Se aplica una vez, a mano.
lago/        El lago de un entorno (buckets, Glue, Athena, rol de ingesta).
modules/     Módulos reutilizables (github-oidc-role).
envs/        Valores por entorno: dev.tfvars, prod.tfvars y sus backend.hcl.
```

## Puesta en marcha

Requisitos: Terraform 1.10 o superior, AWS CLI y credenciales de administrador (temporales, con MFA) de una cuenta de AWS nueva con el plan de pago.

### 1. Bootstrap (una sola vez, a mano)

```bash
cd infra/bootstrap
cp terraform.tfvars.example terraform.tfvars   # completar repo y alertas_email
terraform init
terraform plan
terraform apply
terraform output
```

### 2. Migrar el estado del bootstrap al bucket que se acaba de crear

Crear `infra/bootstrap/backend.tf` con el nombre del bucket (salida `bucket_estado`):

```hcl
terraform {
  backend "s3" {
    bucket       = "o3c-tfstate-<ID_CUENTA>"
    key          = "bootstrap/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

Luego `terraform init -migrate-state`. Los cambios futuros del bootstrap también se aplican a mano.

### 3. Preparar el repositorio

- Reemplazar `ORG` en `envs/*.tfvars` y `.github/CODEOWNERS`.
- Reemplazar `REEMPLAZAR_ID_CUENTA` en `envs/*.backend.hcl`.
- Correr `terraform init` en `bootstrap/` y en `lago/` y versionar los `.terraform.lock.hcl`.
- Configurar GitHub según `../docs/configuracion-github.md`, usando las salidas del bootstrap:
  - `rol_plan_arn` → variable de repositorio `AWS_ROLE_PLAN_ARN`.
  - `rol_apply_dev_arn` → variable `AWS_ROLE_APPLY_ARN` del environment `dev`.
  - `rol_apply_prod_arn` → variable `AWS_ROLE_APPLY_ARN` del environment `infra-prod`.

### 4. Crear el lago

Abrir un PR con los cambios del paso 3. Al fusionarlo, `infra-apply` crea el lago en dev y luego en prod (esta última espera la aprobación del environment `infra-prod`). Al final de cada `apply` se imprimen las salidas:

| Salida | Variable del environment de GitHub |
|---|---|
| `aws_role_arn` | `AWS_ROLE_ARN` |
| `o3c_destino` | `O3C_DESTINO` |
| `o3c_glue_database` | `O3C_GLUE_DATABASE` |

Se cargan en `dev` (salidas del apply de dev) e `ingesta-prod` (salidas del apply de prod).

## Trabajar en el día a día

- Cambios por PR. El CI corre formato, validación, tflint, Trivy y el plan de dev y prod.
- Para probar un recurso nuevo junto con un pipeline: lanzar `infra-apply` a mano desde la rama (aplica solo a dev).
- Nunca `terraform apply` en local, salvo el bootstrap.

## Pendientes y limitaciones

Ver "Limitaciones conocidas" en `CLAUDE.md` de esta carpeta. En particular: este código se generó sin ejecutar `terraform validate`; correrlo antes del primer apply y corregir lo que reporte.
