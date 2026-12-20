# o3c-lago

Lago de datos de O3C (Observatorio Ciudadano Contra la Corrupción): infraestructura como código y pipelines que cargan fuentes públicas de contrataciones y gasto del Estado peruano.

```
infra/     Terraform (base de la cuenta, lago por entorno)
ingesta/   Pipelines en Python (bronze y silver; gold después)
docs/      Decisiones y guías
.github/   CI, despliegue y plantillas
```

## Empezar

1. Leer `docs/repositorios-y-branching.md` (cómo se organiza y se despliega todo).
2. Preparar GitHub y AWS siguiendo `docs/configuracion-github.md` e `infra/README.md`.
3. Probar el pipeline de ejemplo en local, sin AWS:

   ```bash
   cd ingesta
   uv sync
   uv run pytest
   uv run python cli.py ejemplo
   ```

4. Agregar una fuente: ver `ingesta/README.md`.

## Trabajar con Claude Code

El archivo `CLAUDE.md` (y los de `infra/` e `ingesta/`) se cargan solos al abrir el repositorio y le dan el contexto y las reglas del proyecto. Los permisos versionados están en `.claude/settings.json`.

## Seguridad

Ver `SECURITY.md`. Este repositorio no debe contener secretos: el acceso a AWS usa OIDC.
