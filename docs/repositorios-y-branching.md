# Repositorios, despliegue y modelo de ramas

Estado: monorepo `o3c-lago` y desarrollo basado en tronco **aprobados**. Visibilidad pública y entornos dev/prod, **por confirmar**. Esta es la copia del repositorio; las decisiones nuevas se registran aquí, por PR.

## 1. Decisiones

| # | Decisión | Estado | Alternativas descartadas | Revisar si… |
|---|---|---|---|---|
| D11 | IaC con Terraform | Aprobada | CDK, consola manual | — |
| D12 | Un monorepo `o3c-lago` (infraestructura + pipelines del lago). El portal va en un repo aparte | Aprobada | Un repo por componente | Disparadores de §10 |
| D13 | Desarrollo basado en tronco: `main` única rama permanente, ramas cortas, PR obligatorio | Aprobada | GitFlow, ramas por entorno | Versiones que deban mantenerse en paralelo |
| D14 | Repositorios públicos mientras sea viable (capa gratuita completa) | Propuesta | Privados en plan Free (funciones limitadas) | Decisión sobre el portal; elegibilidad a planes superiores |
| D15 | Dos entornos del lago (`dev` y `prod`) en la misma cuenta AWS | Propuesta | Solo `prod` con prefijo de pruebas | — |

## 2. Repositorios

Principio: **la infraestructura vive junto con lo que sirve.**

| Repositorio | Contenido | Despliegue |
|---|---|---|
| `o3c-lago` | `infra/` (Terraform del lago y la base de la cuenta) e `ingesta/` (scrapers, transformaciones, validaciones, SQL de gold) | Infra: `terraform apply` con aprobación. Ingesta: un merge a `main` la despliega; corre por cron |
| `o3c-portal` (futuro) | Aplicación de reportes ciudadanos, con su propia carpeta `infra/` | Propio; fuera del alcance de este repo |

**Por qué un monorepo para el lago:**
- La infraestructura y los pipelines están acoplados: un recurso nuevo y el código que lo usa deben cambiar juntos, en un solo PR.
- Con 4–5 personas, coordinar dos repos (dos PR, orden de merge, dos CI) cuesta cada día. Los argumentos para separar (permisos, ritmo de cambio) se resuelven con *environments* y roles dentro de un mismo repo (§6).
- Con el diseño actual (un bucket por entorno con prefijos, un rol de ingesta, tablas registradas desde el código), una fuente nueva casi nunca necesita cambios de Terraform.

**Sin repositorio todavía:** los modelos de IA. Se decide cuando lleguen.

## 3. Estructura de `o3c-lago`

```
o3c-lago/
  infra/
    bootstrap/          # bucket de estado, proveedor OIDC, roles de infra, presupuesto (una vez, a mano)
    lago/               # el lago de un entorno; se aplica con envs/<entorno>.*
    modules/            # github-oidc-role
    envs/               # dev.tfvars, prod.tfvars y sus backend.hcl
  ingesta/
    fuentes/<fuente>/   # extract.py  transform.py  schema.yml  checks.py
    comun/              # almacen.py  manifest.py  validaciones.py
    tests/  cli.py  pyproject.toml  uv.lock
  docs/
  .github/workflows/
    infra-ci.yml  infra-apply.yml           # CI de infra en todo PR; apply al fusionar cambios en infra/**
    ci.yml  _ejecutar-fuente.yml            # CI de ingesta; el segundo es el workflow reutilizable (plantilla)
    fuente-<fuente>.yml                     # solo cron y parámetros (~15 líneas)
```

## 4. Reglas para poder separar el monorepo en el futuro

1. **Sin referencias cruzadas por ruta** entre `infra/` e `ingesta/`. Lo compartido viaja por configuración (variables de entorno, salidas de Terraform).
2. **Cada carpeta se autocontiene:** README, dependencias y pruebas propias. Cada una podría clonarse sola.
3. **Estados de Terraform separados** (una clave por pila y entorno). Mover una carpeta de repo no mueve el estado.
4. **Workflows autónomos y parametrizados.** El CI corre en todo PR (los checks requeridos deben reportar siempre); el `apply` usa `paths:` sobre `main`. Los reutilizables reciben todo por parámetros.
5. **Nombre del repositorio solo en `envs/*.tfvars` y en `bootstrap`.** La confianza OIDC depende de él (§6); al separar, se cambia ese valor y se aplica.
6. **Tags con prefijo** (`ingesta-v1.2.0`, `infra-v0.3.0`) solo si algún día se versiona.

No se usan submódulos de git, Terragrunt ni herramientas de monorepo (Nx, Bazel): serían sobreingeniería.

## 5. Visibilidad y capa gratuita

- En GitHub Free para organizaciones, los repos públicos tienen el conjunto completo de funciones y los privados uno limitado.
- Actions es gratuito con runners estándar en repos públicos. En privados, la cuota de Free es de 2.000 min/mes según la documentación oficial; otras fuentes la expresan como un monto equivalente a US$12 desde octubre de 2026. **Verificar en *Billing*.** Estimación: 5 fuentes diarias de 10 min suman ~1.500 min/mes.
- Las reglas de protección de despliegue (aprobación manual del `apply`) están incluidas en Free solo para repos públicos.

Condiciones para que un repo público sea seguro:
- Sin secretos en el repo: estado de Terraform en S3 y acceso a AWS por OIDC, sin llaves.
- *Secret scanning* y *push protection* activados.
- Aprobación obligatoria para workflows de colaboradores externos.
- Workflows con `pull_request`, nunca `pull_request_target`.

El ID de la cuenta AWS aparecerá en archivos del repo (`backend.hcl`); AWS no lo considera un secreto.

## 6. Acceso a AWS: OIDC y roles por environment

GitHub emite en cada job un token firmado de corta duración que identifica de dónde viene. AWS lo valida y entrega credenciales temporales. No se guarda ninguna llave en GitHub. El campo `sub` del token identifica al solicitante:

| Situación del job | `sub` |
|---|---|
| Pull request | `repo:ORG/o3c-lago:pull_request` |
| Environment `dev` | `repo:ORG/o3c-lago:environment:dev` |
| Environment `ingesta-prod` | `repo:ORG/o3c-lago:environment:ingesta-prod` |
| Environment `infra-prod` | `repo:ORG/o3c-lago:environment:infra-prod` |

Cada rol de AWS acepta solo el `sub` que le corresponde:

| Rol | Lo asume | Protección | Permisos |
|---|---|---|---|
| `o3c-tf-plan` | `plan` en PR | Ninguna | Solo lectura |
| `o3c-dev-tf-apply` | `apply` a dev | Ninguna (cualquier rama) | Solo recursos `o3c-dev-*` y su estado |
| `o3c-dev-ingesta` | Corridas manuales en dev | Ninguna (cualquier rama) | Escritura en el bucket y la base de Glue de dev |
| `o3c-prod-ingesta` | El cron | Environment `ingesta-prod`, solo `main` | Escritura en el bucket y la base de Glue de prod |
| `o3c-tf-apply` | `apply` a prod | Environment `infra-prod`, solo `main`, con aprobación | Amplios (crea recursos y roles) |

Los PR de forks no reciben token OIDC, por lo que no pueden asumir roles.

## 7. Despliegue

**Infraestructura (`infra/`)**
- PR: `fmt`, `validate`, `tflint`, escaneo de seguridad (Trivy) y `plan` de dev y prod con rol de solo lectura; el plan queda en el resumen del job.
- Desde la rama, a mano (`workflow_dispatch`): `apply` a `dev`, para probar el recurso junto con el pipeline en el mismo PR.
- Merge a `main`: `apply` a `dev` y luego a `prod`, este último con aprobación en `infra-prod`.
- Estado en S3 con versionado y bloqueo nativo (`use_lockfile`, Terraform ≥ 1.10). Sin DynamoDB.
- *Bootstrap*: se aplica a mano una vez (ver `infra/README.md`).

**Ingesta (`ingesta/`)**
- PR: lint, pruebas con datos de ejemplo (sin red) y validación de esquemas. No hay paso de despliegue.
- Pruebas manuales: `workflow_dispatch` desde cualquier rama con `entorno=dev`.
- Producción: el cron corre sobre `main`. La protección está en `main` (PR y revisión) y en el rol, que solo confía en el environment `ingesta-prod`. No se pone aprobación sobre el cron, porque cada corrida quedaría esperando.
- Reversión: revertir el commit. Silver se reprocesa desde bronze con `--stage silver --fecha`.
- Fallas en producción: un *issue* automático con etiqueta `pipeline-falla`.
- Riesgo: en repos públicos, los workflows programados se desactivan tras 60 días sin actividad. Mitigar con una verificación de frescura de los datos.

## 8. Modelo de ramas

Desarrollo basado en tronco (*trunk-based*).

- **`main`**: única rama permanente. Siempre desplegable; de ella parte el cron de producción.
- **Ramas de trabajo**: nacen de `main`, duran idealmente 1–2 días y vuelven por PR. Nombres: `fuente/<nombre>`, `infra/<tema>`, `fix/<tema>`, `docs/<tema>`.
- **Sin** `develop`, ramas de release ni ramas por entorno: los entornos son *environments* de GitHub.
- **Sin tags** por ahora: el SHA del commit queda en el manifest de cada corrida.

**Reglas de `main` (ruleset, gratuito en repo público):**
- Sin commits directos; todo por PR.
- 1 aprobación (2 en rutas con CODEOWNERS: `infra/` y `.github/`).
- CI obligatorio en verde.
- Rama actualizada con `main` antes del merge.
- Merge por *squash*.
- Rama eliminada automáticamente tras el merge.

**Cuidados con `dev`:**
- Dos `apply` a dev desde ramas distintas se serializan con `concurrency`; el resultado es el de la última. Avisar en el canal del equipo antes de usarlo.
- Un `apply` desde una rama abandonada deja recursos huérfanos. Mitigación: al fusionar cualquier PR dev vuelve a coincidir con `main`, y conviene un `apply` semanal de dev desde `main`.

**Correcciones urgentes:** sin flujo especial. Rama `fix/...` desde `main`, PR con aprobación y merge. Ante una falla en producción, primero se revierte el commit y luego se corrige.

## 9. Seguridad liviana y gratuita

- Dependabot para actions, dependencias Python y proveedores de Terraform.
- CodeQL para Python.
- Actions fijadas por SHA, `permissions:` mínimos y `concurrency` por fuente.
- 2FA obligatorio en la organización y al menos 2 propietarios.

## 10. Cuándo separar el monorepo

Revisar cada trimestre. Separar si aparece alguno de estos casos:
- Una persona o equipo dedicado a la plataforma.
- Varios productos que comparten recursos.
- Una exigencia de visibilidad o auditoría distinta para la infraestructura.
- Fricción medida (PR esperando revisiones de áreas ajenas, CI lento por rutas no relacionadas).

Procedimiento (≈ medio día más la revisión, estimación):
1. Extraer cada carpeta con su historial: `git filter-repo --subdirectory-filter <carpeta>` sobre un clon nuevo.
2. Crear el repo nuevo y subir el resultado.
3. Mover los workflows, CODEOWNERS y la configuración de Dependabot.
4. Recrear *environments*, secretos y protecciones de rama (issues y PR abiertos no se mueven).
5. Cambiar el nombre del repo en `envs/*.tfvars` y en `bootstrap`, y aplicar, para actualizar la confianza OIDC.
6. Dejar un aviso en el README del repo original.

Separar un monorepo es más barato que fusionar repos separados, por eso se empieza por el monorepo.
