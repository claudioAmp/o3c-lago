"""Punto de entrada de los pipelines.

Uso:
    python cli.py <fuente> [--stage bronze|silver|all] [--fecha YYYY-MM-DD]

El destino (local o S3) se define con la variable de entorno O3C_DESTINO (ver comun/almacen.py).
"""

import argparse
import importlib
import re
from datetime import datetime
from zoneinfo import ZoneInfo


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description="Ejecuta el pipeline de una fuente")
    parser.add_argument("fuente", help="Nombre de la carpeta en fuentes/")
    parser.add_argument("--stage", choices=["bronze", "silver", "all"], default="all")
    parser.add_argument("--fecha", help="Fecha de ingesta YYYY-MM-DD (por defecto, hoy en Lima)")
    args = parser.parse_args(argv)

    if not re.fullmatch(r"[a-z0-9_]+", args.fuente):
        parser.error("El nombre de la fuente solo admite minúsculas, dígitos y guion bajo")
    fecha = args.fecha or datetime.now(ZoneInfo("America/Lima")).date().isoformat()
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", fecha):
        parser.error("La fecha debe tener el formato YYYY-MM-DD")

    if args.stage in ("bronze", "all"):
        extract = importlib.import_module(f"fuentes.{args.fuente}.extract").extract
        info = extract(fecha)
        print(f"bronze ok: {info['archivo']} ({info['bytes']} bytes, sha256={info['sha256'][:12]})")

    if args.stage in ("silver", "all"):
        transform = importlib.import_module(f"fuentes.{args.fuente}.transform").transform
        filas = transform(fecha)
        print(f"silver ok: {filas} filas")


if __name__ == "__main__":
    main()
