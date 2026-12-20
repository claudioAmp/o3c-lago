# Lago de datos e ingesta

Diseño del lago de datos de O3C. Los datos son públicos (fuentes del Estado); los datos de reportantes del portal no entran aquí.

## 1. Flujo

```mermaid
flowchart LR
  SRC[Fuentes públicas<br/>visitas al Congreso, contrataciones,<br/>proveedores, etc.] --> EX

  subgraph GHA[GitHub Actions - un workflow por fuente]
    EX[extract] --> TR[transform]
  end

  EX -->|archivo original + manifest| B[(bronze/)]
  B --> TR
  TR -->|Parquet limpio| S[(silver/)]
  S --> G[gold: SQL versionado]
  G --> GD[(gold/)]
  B & S & GD --> CAT[Glue Data Catalog] --> ATH[Athena]
  S & GD -.-> DUCK[DuckDB<br/>análisis del equipo]
```

Gold y su consumo desde el portal quedan para una etapa posterior.

## 2. Ejecución: GitHub Actions programado

- Un workflow por fuente, con `schedule` (cron) y `workflow_dispatch` (ejecución manual con parámetros). Todos invocan al workflow reutilizable `_ejecutar-fuente.yml`.
- Credenciales por OIDC hacia un rol de IAM por entorno, sin llaves. Ver `repositorios-y-branching.md` §6.
- Límites a considerar: máximo 6 h por job; el cron puede demorar varios minutos en horas de alta carga; en repos públicos los workflows programados se desactivan tras 60 días sin actividad.
- `concurrency` por fuente y entorno, para que no corran dos ejecuciones de la misma fuente a la vez.
- Scrapers con navegador (Selenium o Playwright) funcionan en los runners de GitHub. Si una fuente bloquea las IP de GitHub, mover esa fuente a un runner propio.

## 3. Arquitectura medallón

Un bucket S3 por entorno, con acceso público bloqueado y cifrado SSE-S3. Las capas son prefijos:

```
s3://o3c-<entorno>-lago-<cuenta>/
  bronze/<fuente>/<dataset>/fecha_ingesta=YYYY-MM-DD/<archivo_original>
  bronze/<fuente>/<dataset>/fecha_ingesta=YYYY-MM-DD/_manifest.json
  silver/<fuente>/<dataset>/anio=YYYY/mes=MM/part-*.parquet
  gold/<tabla>/part-*.parquet
s3://o3c-<entorno>-athena-<cuenta>/   # resultados de Athena, expiran a los 7 días
```

| Capa | Contenido | Reglas |
|---|---|---|
| **bronze** | Archivo tal cual lo entrega la fuente, más un manifest | **Inmutable.** Es evidencia de qué decía la fuente en cada fecha |
| **silver** | Parquet limpio por fuente: tipos correctos, nombres normalizados, sin duplicados, códigos estandarizados (UBIGEO, RUC, código único de inversión, fechas ISO) | **Reproducible** desde bronze. Se reconstruye si cambian las reglas de limpieza |
| **gold** | Tablas de consumo: cruces entre fuentes y agregados | Pocas tablas, definidas por las necesidades del portal. SQL versionado |

**Manifest por corrida:** fuente, URL, fecha y hora, nombre y tamaño del archivo, SHA-256, versión del código (SHA del commit) y estado.

**Ciclo de vida S3:** bronze pasa a Standard-IA a los 90 días y a Glacier Instant Retrieval al año. Las versiones antiguas de silver y gold se eliminan a los 30 días.

## 4. Formato de tablas: Hive ahora, Iceberg con disparador

| | Parquet estilo Hive + Glue | Iceberg |
|---|---|---|
| Escritura desde Python | Trivial (`awswrangler`, `pyarrow`) | PyIceberg o SQL en Athena |
| Actualizar o borrar filas | No: se sobrescribe la partición | Sí (`MERGE`, `UPDATE`, `DELETE`) |
| Historial y *time travel* | No (se cubre con bronze) | Sí |
| Evolución de esquema | Frágil | Robusta |
| Mantenimiento | Casi ninguno | `OPTIMIZE` y `VACUUM` periódicos |

**Decisión:** Parquet estilo Hive en silver y gold. Las cargas por lotes sobrescriben la partición del periodo, por lo que son idempotentes: si un job falla, se reejecuta sin dejar datos a medias.

**Pasar una tabla a Iceberg cuando:** (1) una fuente actualiza registros existentes y reescribir particiones se vuelve caro; (2) se necesita historial por registro dentro de la tabla; (3) los cambios de esquema rompen consultas con frecuencia. La migración es tabla por tabla.

## 5. Escritura sin Spark

El volumen cabe en una máquina. `awswrangler.s3.to_parquet(..., dataset=True, mode="overwrite_partitions", database=..., table=...)` escribe Parquet y registra la tabla y las particiones en Glue en un solo paso. Para datasets grandes, procesar por lotes o con DuckDB. No se usan Glue Crawlers: las tablas se definen desde el código, para evitar costos y esquemas inferidos de forma inconsistente.

## 6. Calidad de datos

Validaciones mínimas en silver (`checks.py` y `schema.yml`), que **hacen fallar el job**:
- Número de filas dentro de un rango esperado respecto a la corrida anterior (pendiente de implementar).
- Columnas clave sin nulos y con formato válido (UBIGEO de 6 dígitos, RUC de 11, fechas en rango).
- Esquema igual al declarado. Una columna nueva o faltante genera alerta y no se publica.

Si un job falla, GitHub notifica al equipo (issue automático en producción) y gold no se recalcula con datos incompletos.

## 7. Consumo

| Consumidor | Cómo |
|---|---|
| Analistas del equipo | DuckDB local leyendo Parquet de S3, o Athena en la consola |
| Dashboard interno | Athena con *workgroup* limitado a 1 GB escaneado por consulta |
| Modelos de IA | Por definir; leerán silver y gold |

## 8. Costos estimados

| Concepto | Estimado/mes |
|---|---|
| S3 (pocos GB entre las tres capas) | menos de US$1 |
| Glue Data Catalog | US$0 (primer millón de objetos gratis) |
| Athena | menos de US$1–2 con Parquet y particiones (US$5/TB escaneado) |
| GitHub Actions | US$0 en repo público |
| **Total** | **≈ US$1–3** |

Alternativas descartadas por ahora: Redshift, Snowflake y Databricks. El volumen actual no justifica su costo mínimo ni la complejidad de Spark.
