# ingesta

Pipelines de ingesta del lago. Se carga además del `CLAUDE.md` de la raíz.

## Reglas

- Una fuente es una carpeta `fuentes/<fuente>/` con `extract.py`, `transform.py`, `checks.py` y `schema.yml`. Para una nueva, copiar `fuentes/ejemplo/` y seguir `README.md`.
- **Bronze es inmutable**: se guarda el archivo tal cual lo entrega la fuente, más `_manifest.json` (SHA-256, commit). No transformar nada en `extract`.
- **Silver es reproducible desde bronze** y gobernado por `schema.yml`. Una columna nueva o faltante hace fallar el job, no se publica.
- **Idempotencia**: repetir una corrida no duplica datos (silver sobrescribe las particiones tocadas).
- Los `checks` hacen fallar el job (lanzan `ErrorDeCalidad`). Nunca silenciar un check para que pase.
- Las pruebas no usan red ni AWS: la fuente de ejemplo trae datos embebidos. Para fuentes reales, guardar un archivo pequeño de muestra en `tests/`.
- Sin datos reales ni personales en el repo. `datos_locales/` está ignorado por git.
- El destino se define con `O3C_DESTINO` (`local` o `s3://bucket`). Todo acceso al almacenamiento pasa por `comun/almacen.py`.
- No agregar dependencias sin necesidad; después de cambiar `pyproject.toml`, actualizar `uv.lock` (`uv lock`).
- Si una fuente requiere navegador (Selenium/Playwright) o la bloquea la IP de GitHub, consultar antes de implementarla: puede requerir otro tipo de runner.

## Pendientes conocidos

- La ruta S3 de `comun/almacen.py` (boto3 y awswrangler) no se probó contra una cuenta real. Probarla primero en dev.
- Falta el check de volumen contra la corrida anterior (variación de filas dentro de un rango).
- Gold (SQL en `gold/`) aún no tiene workflow.
