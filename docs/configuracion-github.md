# Configuración de GitHub

Lista de verificación para dejar la organización y el repositorio listos. Se hace una sola vez y después se revisa cuando cambie algo. Las rutas de menú de GitHub pueden variar; lo importante es el resultado.

## 1. Organización

- [ ] Crear la organización (plan Free) y definir su nombre. Reemplazarlo donde diga `ORG` en `.github/CODEOWNERS` y `infra/envs/*.tfvars`.
- [ ] Exigir 2FA a todos los miembros.
- [ ] Al menos 2 propietarios (evita depender de una sola persona).
- [ ] Crear los equipos `mantenedores` (todo el equipo técnico, con permiso de escritura) e `infra-owners` (2 o 3 personas que revisan `infra/` y `.github/`).

## 2. Repositorio `o3c-lago`

- [ ] Crear el repositorio público (decisión D14 por confirmar) y subir este contenido.
- [ ] Activar Dependabot alerts y Dependabot security updates.
- [ ] Activar *secret scanning* y *push protection*.
- [ ] Activar *code scanning* con la configuración por defecto (CodeQL, Python).
- [ ] En Actions: permisos por defecto del `GITHUB_TOKEN` en solo lectura, y exigir aprobación para workflows de todos los colaboradores externos.
- [ ] Crear la etiqueta `pipeline-falla` (el workflow la crea si no existe).
- [ ] En General: permitir solo *squash merge* y eliminar la rama automáticamente al fusionar.

## 3. Ruleset de `main`

- [ ] Exigir pull request antes de fusionar: 1 aprobación, y revisión de los *code owners*.
- [ ] Exigir los checks `pruebas` (workflow `ci-ingesta`) y `estatico` (workflow `infra-ci`) en verde. Ambos workflows corren en todo PR, sin filtro de rutas, para que el check requerido siempre reporte. Los checks aparecen en la lista solo después de haber corrido una vez.
- [ ] Exigir que la rama esté actualizada con `main`.
- [ ] Bloquear el force push y el borrado de `main`.

## 4. Environments

Se crean en Settings, Environments. Cada uno aporta las reglas de protección y la identidad (`sub`) con la que el job entra a AWS.

| Environment | Ramas permitidas | Aprobación | Variables |
|---|---|---|---|
| `dev` | Todas | No | `AWS_ROLE_APPLY_ARN` (rol de apply de dev), `AWS_ROLE_ARN` (rol de ingesta dev), `O3C_DESTINO`, `O3C_GLUE_DATABASE`, `AWS_REGION` |
| `ingesta-prod` | Solo `main` | No (el cron no puede esperar) | `AWS_ROLE_ARN` (rol de ingesta prod), `O3C_DESTINO`, `O3C_GLUE_DATABASE`, `AWS_REGION` |
| `infra-prod` | Solo `main` | Sí: al menos 1 revisor, sin auto-aprobación | `AWS_ROLE_APPLY_ARN` (rol de apply prod), `AWS_REGION` |

Variable de repositorio (Settings, Secrets and variables, Variables): `AWS_ROLE_PLAN_ARN` y, opcionalmente, `AWS_REGION`.

Los valores salen de `infra/bootstrap` (roles de infraestructura) y de `infra/lago` (rol de ingesta y destino); el orden está en `infra/README.md`. Son variables y no secretos: ningún valor es sensible.

## 5. Antes de activar el cron de una fuente

- [ ] La fuente corrió bien en `dev` desde su rama.
- [ ] Los checks y el esquema están revisados.
- [ ] Se descomentó `schedule:` en `fuente-<fuente>.yml` (11:00 UTC = 06:00 en Lima).
- [ ] Se midió cuántos minutos consume una corrida.
