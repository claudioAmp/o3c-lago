"""Acceso al almacenamiento del lago: carpeta local o S3.

El destino se elige con la variable de entorno O3C_DESTINO:
  - sin definir o "local": escribe en la carpeta O3C_RAIZ_LOCAL (por defecto ./datos_locales).
  - "s3://<bucket>": escribe en S3 (y registra silver en Glue con O3C_GLUE_DATABASE).

Las claves tienen la forma "bronze/<fuente>/<dataset>/fecha_ingesta=YYYY-MM-DD/<archivo>".
"""

import os
import shutil
from pathlib import Path

import pandas as pd


def destino() -> str:
    return os.environ.get("O3C_DESTINO", "local")


def _es_s3() -> bool:
    return destino().startswith("s3://")


def _bucket() -> str:
    return destino().removeprefix("s3://").strip("/")


def _raiz_local() -> Path:
    return Path(os.environ.get("O3C_RAIZ_LOCAL", "datos_locales"))


def guardar_bytes(clave: str, datos: bytes) -> None:
    if _es_s3():
        import boto3

        boto3.client("s3").put_object(Bucket=_bucket(), Key=clave, Body=datos)
        return
    archivo = _raiz_local() / clave
    archivo.parent.mkdir(parents=True, exist_ok=True)
    archivo.write_bytes(datos)


def leer_bytes(clave: str) -> bytes:
    if _es_s3():
        import boto3

        return boto3.client("s3").get_object(Bucket=_bucket(), Key=clave)["Body"].read()
    return (_raiz_local() / clave).read_bytes()


def guardar_silver(df: pd.DataFrame, fuente: str, dataset: str, particiones: list[str]) -> None:
    """Escribe Parquet particionado estilo Hive, sobrescribiendo solo las particiones tocadas.

    Es idempotente: repetir la corrida deja el mismo resultado.
    """
    base = f"silver/{fuente}/{dataset}"
    if _es_s3():
        import awswrangler as wr

        wr.s3.to_parquet(
            df=df,
            path=f"s3://{_bucket()}/{base}/",
            dataset=True,
            mode="overwrite_partitions",
            partition_cols=particiones,
            database=os.environ["O3C_GLUE_DATABASE"],
            table=f"{fuente}_{dataset}",
        )
        return

    raiz = _raiz_local() / base
    for valores, grupo in df.groupby(particiones):
        if not isinstance(valores, tuple):
            valores = (valores,)
        carpeta = raiz / "/".join(f"{c}={v}" for c, v in zip(particiones, valores, strict=True))
        if carpeta.exists():
            shutil.rmtree(carpeta)
        carpeta.mkdir(parents=True)
        grupo.drop(columns=particiones).to_parquet(carpeta / "part-0.parquet", index=False)
