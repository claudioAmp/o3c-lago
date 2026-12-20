"""Validaciones comunes de silver. Cualquier fallo lanza ErrorDeCalidad y hace fallar el job."""

from pathlib import Path

import pandas as pd
import yaml


class ErrorDeCalidad(Exception):
    pass


def cargar_esquema(ruta: Path) -> dict[str, str]:
    """Lee schema.yml: {columna: tipo}, con tipos int, float, str o date."""
    return yaml.safe_load(ruta.read_text(encoding="utf-8"))["columnas"]


def aplicar_esquema(df: pd.DataFrame, esquema: dict[str, str]) -> pd.DataFrame:
    """Verifica que las columnas coincidan exactamente con el esquema y convierte los tipos."""
    esperadas, recibidas = set(esquema), set(df.columns)
    if esperadas != recibidas:
        raise ErrorDeCalidad(
            f"Esquema distinto. Faltan: {sorted(esperadas - recibidas)}. "
            f"Sobran: {sorted(recibidas - esperadas)}."
        )
    df = df[list(esquema)].copy()
    for columna, tipo in esquema.items():
        try:
            if tipo == "int":
                df[columna] = pd.to_numeric(df[columna]).astype("int64")
            elif tipo == "float":
                df[columna] = pd.to_numeric(df[columna]).astype("float64")
            elif tipo == "date":
                df[columna] = pd.to_datetime(df[columna], format="%Y-%m-%d").dt.date
            elif tipo == "str":
                df[columna] = df[columna].astype("string").str.strip()
            else:
                raise ErrorDeCalidad(f"Tipo no soportado en el esquema: {tipo}")
        except (ValueError, TypeError) as error:
            raise ErrorDeCalidad(
                f"La columna '{columna}' no cumple el tipo {tipo}: {error}"
            ) from error
    return df


def verificar_filas(df: pd.DataFrame, minimo: int = 1) -> None:
    if len(df) < minimo:
        raise ErrorDeCalidad(f"Se esperaban al menos {minimo} filas y llegaron {len(df)}.")


def verificar_sin_nulos(df: pd.DataFrame, columnas: list[str]) -> None:
    for columna in columnas:
        nulos = int(df[columna].isna().sum())
        if nulos:
            raise ErrorDeCalidad(f"La columna '{columna}' tiene {nulos} valores nulos.")


def verificar_formato(df: pd.DataFrame, columna: str, patron: str) -> None:
    invalidos = int((~df[columna].astype("string").str.fullmatch(patron).fillna(False)).sum())
    if invalidos:
        raise ErrorDeCalidad(
            f"La columna '{columna}' tiene {invalidos} valores que no cumplen {patron}."
        )
