"""Etapa silver de la fuente de ejemplo: lee bronze, aplica el esquema, valida y publica."""

import io
from pathlib import Path

import pandas as pd

from comun import almacen, validaciones
from fuentes.ejemplo import checks
from fuentes.ejemplo.extract import DATASET, FUENTE, clave_bronze


def transform(fecha: str) -> int:
    datos = almacen.leer_bytes(clave_bronze(fecha))
    df = pd.read_csv(io.BytesIO(datos), dtype=str)

    esquema = validaciones.cargar_esquema(Path(__file__).with_name("schema.yml"))
    df = validaciones.aplicar_esquema(df, esquema)
    df = df.drop_duplicates()
    checks.verificar(df)

    fechas = pd.to_datetime(df["fecha"])
    df["anio"] = fechas.dt.strftime("%Y")
    df["mes"] = fechas.dt.strftime("%m")

    almacen.guardar_silver(df, FUENTE, DATASET, particiones=["anio", "mes"])
    return len(df)
