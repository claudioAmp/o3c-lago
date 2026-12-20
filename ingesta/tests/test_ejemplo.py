import hashlib
import json

import pandas as pd
import pytest

import cli
from comun import validaciones
from fuentes.ejemplo import checks


@pytest.fixture(autouse=True)
def destino_local(tmp_path, monkeypatch):
    monkeypatch.delenv("O3C_DESTINO", raising=False)
    monkeypatch.setenv("O3C_RAIZ_LOCAL", str(tmp_path))
    return tmp_path


def test_pipeline_completo_escribe_bronze_y_silver(destino_local):
    cli.main(["ejemplo", "--fecha", "2026-12-19"])

    bronze = destino_local / "bronze/ejemplo/obras/fecha_ingesta=2026-12-19"
    datos = (bronze / "obras.csv").read_bytes()
    info = json.loads((bronze / "_manifest.json").read_text())
    assert info["sha256"] == hashlib.sha256(datos).hexdigest()
    assert info["estado"] == "ok"

    silver = pd.read_parquet(destino_local / "silver/ejemplo/obras")
    assert len(silver) == 3
    assert set(silver["anio"].astype(str)) == {"2026"}
    assert set(silver["mes"].astype(str)) == {"11", "12"}


def test_repetir_la_corrida_no_duplica_datos(destino_local):
    cli.main(["ejemplo", "--fecha", "2026-12-19"])
    cli.main(["ejemplo", "--fecha", "2026-12-19", "--stage", "silver"])

    silver = pd.read_parquet(destino_local / "silver/ejemplo/obras")
    assert len(silver) == 3


def test_ubigeo_invalido_hace_fallar_los_checks():
    df = pd.DataFrame({"id": [1], "ubigeo": ["15"], "monto": [1.0], "fecha": ["2026-01-01"]})
    with pytest.raises(validaciones.ErrorDeCalidad):
        checks.verificar(df)


def test_columna_nueva_hace_fallar_el_esquema():
    df = pd.DataFrame(
        {"id": ["1"], "ubigeo": ["150101"], "monto": ["1"], "fecha": ["2026-01-01"], "x": [1]}
    )
    esquema = {"id": "int", "ubigeo": "str", "monto": "float", "fecha": "date"}
    with pytest.raises(validaciones.ErrorDeCalidad):
        validaciones.aplicar_esquema(df, esquema)


def test_nombre_de_fuente_invalido_se_rechaza():
    with pytest.raises(SystemExit):
        cli.main(["../otra"])
