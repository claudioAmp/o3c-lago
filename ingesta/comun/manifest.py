"""Manifest de cada corrida de bronze: permite saber qué archivo alimentó cada silver."""

import hashlib
import os
from datetime import UTC, datetime


def crear(
    fuente: str, dataset: str, fecha: str, archivo: str, datos: bytes, url: str, estado: str = "ok"
) -> dict:
    return {
        "fuente": fuente,
        "dataset": dataset,
        "fecha_ingesta": fecha,
        "url": url,
        "archivo": archivo,
        "bytes": len(datos),
        "sha256": hashlib.sha256(datos).hexdigest(),
        "commit": os.environ.get("GITHUB_SHA", "local"),
        "creado_utc": datetime.now(UTC).isoformat(timespec="seconds"),
        "estado": estado,
    }
