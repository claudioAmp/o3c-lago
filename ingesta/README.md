# ingesta

Pipelines que descargan fuentes públicas y las cargan al lago de datos (bronze, silver; gold más adelante). Ver `../docs/lago-de-datos.md` para el diseño.

## Ejecutar en local

Requiere [uv](https://docs.astral.sh/uv/).

```bash
cd ingesta
uv sync                              # instala dependencias desde uv.lock
uv run pytest                        # pruebas, sin red ni AWS
uv run ruff check . && uv run ruff format --check .
uv run python cli.py ejemplo         # escribe en ./datos_locales (ignorado por git)
uv run python cli.py ejemplo --stage silver --fecha 2026-12-19
```

## Destino

| `O3C_DESTINO` | Efecto |
|---|---|
| sin definir o `local` | Escribe en `O3C_RAIZ_LOCAL` (por defecto `./datos_locales`) |
| `s3://<bucket>` | Escribe en S3 y registra silver en Glue (requiere `O3C_GLUE_DATABASE` y credenciales AWS) |

La ruta S3 usa `boto3` y `awswrangler`, y todavía no se probó contra una cuenta real. Debe probarse primero en `dev`.

## Agregar una fuente

1. Copiar `fuentes/ejemplo/` a `fuentes/<nueva>/` (solo minúsculas, dígitos y guion bajo).
2. En `extract.py`: cambiar `FUENTE`, `DATASET`, `URL` y reemplazar `descargar()`.
3. En `schema.yml`: declarar las columnas y tipos de silver.
4. En `transform.py` y `checks.py`: ajustar la limpieza y las validaciones.
5. Copiar `.github/workflows/fuente-ejemplo.yml` a `fuente-<nueva>.yml` y cambiar el nombre de la fuente y el cron.
6. Agregar pruebas con datos de ejemplo (sin red) en `tests/`.
7. Probar en `dev` desde la rama (workflow `fuente-<nueva>`, `entorno=dev`) y recién entonces abrir el PR.

## Criterios para considerar terminada una fuente

- Idempotente: repetir la corrida no duplica datos.
- Bronze inmutable con manifest (SHA-256 y commit).
- Silver gobernado por `schema.yml`; los checks hacen fallar el job.
- Probada en local con datos de ejemplo y luego en `dev`.
- README de la fuente: URL, frecuencia, claves y particularidades.
- Minutos por corrida medidos.
