# O3C – o3c-lago

Plataforma de fiscalización ciudadana de la inversión pública en el Perú, desarrollada por un equipo voluntario de 4 a 5 personas con recursos limitados. Este repositorio contiene el **lago de datos**: la infraestructura (Terraform) y los pipelines de ingesta que cargan fuentes públicas. El portal de reportes ciudadanos vive en otro repositorio (`o3c-portal`) y por ahora es independiente.

El lago alimenta, más adelante, algoritmos de IA para detectar indicadores de riesgo de corrupción.

## Cómo trabajar con el equipo

- Responder en español, con tono formal y fácil de entender. No sobreexplicar: dar más detalle solo si se pide.
- Elegir lo más simple que cumpla: equipo pequeño, presupuesto limitado, capa gratuita. Evitar la sobreingeniería.
- Antes de un cambio grande, proponer un plan breve y esperar confirmación. No hacer cambios que no se pidieron.
- Sin emojis en el código ni en la documentación técnica. Identificadores y comentarios en español, como el resto del repo.

## Estructura

- `infra/`: Terraform. `bootstrap/` (base de la cuenta, se aplica una vez a mano), `lago/` (un entorno), `modules/`, `envs/` (valores de dev y prod).
- `ingesta/`: pipelines en Python. `fuentes/<fuente>/` (extract, transform, checks, schema.yml), `comun/`, `tests/`, `cli.py`.
- `.github/workflows/`: `infra-ci`, `infra-apply`, `ci` (ingesta), `_ejecutar-fuente` (reutilizable) y `fuente-<fuente>`.
- `docs/`: decisiones y guías. Empezar por `docs/repositorios-y-branching.md`.

## Decisiones vigentes

- Monorepo para infraestructura y pipelines del lago. Separarlos solo con los disparadores de `docs/repositorios-y-branching.md`.
- Desarrollo basado en tronco: `main` protegida, ramas cortas, PR obligatorio, merge por squash.
- Dos entornos del lago, `dev` y `prod`, en la misma cuenta AWS. Todo lo de dev lleva el prefijo `o3c-dev-` (los permisos dependen de eso).
- AWS se accede con OIDC desde GitHub Actions. No hay llaves ni secretos en el repo.
- Medallón en S3: bronze (original, inmutable), silver (Parquet limpio), gold (tablas de consumo). Detalle en `docs/lago-de-datos.md`.

## Reglas que no se rompen

- **Nunca** ejecutar `terraform apply` ni `destroy` en local. Los cambios de infraestructura se aplican por el pipeline. Solo el bootstrap se aplica a mano, por una persona administradora.
- No poner secretos, llaves ni datos personales en el repo, ni en tests ni en ejemplos.
- No referenciar por ruta entre `infra/` e `ingesta/`. Lo compartido viaja por configuración (variables de entorno).
- Cada fuente nueva debe cumplir los criterios de terminado de `ingesta/README.md`.

## Comandos frecuentes

```bash
cd ingesta && uv sync                       # dependencias
cd ingesta && uv run pytest                 # pruebas (sin red ni AWS)
cd ingesta && uv run ruff check . && uv run ruff format --check .
cd ingesta && uv run python cli.py ejemplo  # corrida local en ./datos_locales
terraform fmt -check -recursive infra       # formato de Terraform (desde la raíz)
```

## Ramas y PR

Rama desde `main` (`fuente/<nombre>`, `infra/<tema>`, `fix/<tema>`, `docs/<tema>`), PR con CI en verde y 1 aprobación (2 en `infra/` y `.github/`, vía CODEOWNERS). Probar en dev antes de pedir revisión.

## Más contexto

@docs/repositorios-y-branching.md
@docs/lago-de-datos.md
@docs/configuracion-github.md
