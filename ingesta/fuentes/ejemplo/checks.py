"""Validaciones de calidad de la fuente. Cualquier fallo detiene el job y no publica silver."""

import pandas as pd

from comun import validaciones


def verificar(df: pd.DataFrame) -> None:
    validaciones.verificar_filas(df, minimo=1)
    validaciones.verificar_sin_nulos(df, ["id", "ubigeo", "fecha"])
    validaciones.verificar_formato(df, "ubigeo", r"\d{6}")
