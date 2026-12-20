"""Etapa bronze de la fuente de ejemplo.

Guarda el archivo tal como lo entrega la fuente, sin modificarlo, y un manifest.
Para una fuente real, solo se reemplaza descargar().
"""

import json

from comun import almacen, manifest

FUENTE = "ejemplo"
DATASET = "obras"
URL = "https://example.org/obras.csv"  # reemplazar por la URL real
ARCHIVO = "obras.csv"

_CSV_DE_EJEMPLO = (
    b"id,ubigeo,monto,fecha\n"
    b"1,150101,125000.50,2026-11-03\n"
    b"2,150102,98000.00,2026-11-15\n"
    b"3,080101,450000.00,2026-12-01\n"
)


def descargar() -> bytes:
    """Reemplazar por la descarga real, por ejemplo requests.get(URL, timeout=60).content."""
    return _CSV_DE_EJEMPLO


def clave_bronze(fecha: str, nombre: str = ARCHIVO) -> str:
    return f"bronze/{FUENTE}/{DATASET}/fecha_ingesta={fecha}/{nombre}"


def extract(fecha: str) -> dict:
    datos = descargar()
    almacen.guardar_bytes(clave_bronze(fecha), datos)
    info = manifest.crear(FUENTE, DATASET, fecha, ARCHIVO, datos, URL)
    almacen.guardar_bytes(clave_bronze(fecha, "_manifest.json"), json.dumps(info).encode())
    return info
