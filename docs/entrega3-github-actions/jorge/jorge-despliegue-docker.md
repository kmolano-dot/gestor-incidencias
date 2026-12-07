# Construcción y despliegue con Docker — Tercera entrega

**Responsable:** Jorge Silva Álvarez (`Jandresi`)  
**Proyecto:** Gestor de Incidencias  
**Entrega:** tercera (GitHub Actions) — punto 2  
**Fecha:** 7 de diciembre de 2026  
**Alcance:** construir las imágenes y levantar Flask y PostgreSQL dentro del workflow, para que los demás puntos comprueben el sistema desplegado.

## Contexto

La tercera entrega se reparte en cinco puntos dentro de un mismo workflow. El punto 2 es la construcción y el despliegue con Docker: GitHub Actions parte de una máquina limpia, genera la configuración, construye la imagen de Flask, levanta PostgreSQL y deja los dos contenedores disponibles para las comprobaciones de los demás integrantes.

El workflow base se integró en el pull request [#22](https://github.com/kmolano-dot/gestor-incidencias/pull/22), propuesto por Diego. En este aporte se asume ese bloque, se ajusta para que la construcción sea verificable y se corrige un problema de seguridad: el archivo `.env` generado en el runner podía quedar copiado dentro de la imagen de Flask.

## Qué se hizo

- Se agregó `.dockerignore` para excluir del contexto de construcción los archivos que la aplicación no necesita: `.env`, `.git`, pruebas, documentación, scripts de CI, archivos de Compose y el informe.
- Se separó el bloque del punto 2 en pasos más claros:
  1. validar la configuración con `docker compose config --quiet`;
  2. construir las imágenes con `docker compose build`;
  3. comprobar que `.env`, `.git`, `docs` y `tests` no quedaron dentro de la imagen;
  4. levantar los contenedores con `docker compose up -d` y mostrar `docker compose ps` y `docker compose images`.
- Se actualizó el README para explicar que la imagen se construye con `.dockerignore`.

No se modificó el `dockerfile`, el `docker-compose.yaml` ni los bloques de los otros puntos.

## Por qué el `.dockerignore`

El workflow genera un `.env` con una contraseña aleatoria antes de construir la imagen. El `dockerfile` termina con:

```dockerfile
COPY . .
```

Sin `.dockerignore`, ese `COPY` también copiaba el `.env` dentro de `/app`, junto con `.git`, las pruebas y la documentación. Aunque el runner es temporal, la contraseña no debe quedar dentro de una imagen. Con `.dockerignore`, el archivo se excluye del contexto y Compose lo sigue usando en tiempo de ejecución mediante `env_file`, sin copiarlo a la imagen.

## Cómo se comprueba

Desde la raíz del repositorio, con Docker Desktop abierto:

```powershell
docker compose config --quiet
docker compose build
docker compose run --rm --no-deps web sh -c "test ! -f /app/.env && test ! -d /app/.git && test ! -d /app/docs && test ! -d /app/tests"
docker compose up -d
docker compose ps
curl.exe http://127.0.0.1:5000/salud
python scripts/verificar_flask_desplegado.py
$env:BASE_URL = "http://127.0.0.1:5000"
python scripts/verificar_despliegue.py
```

En Bash o Zsh, el último bloque se ejecuta con `export BASE_URL="http://127.0.0.1:5000"`.

## Resultados locales

Comprobación hecha el 7 de diciembre de 2026:

| Comprobación | Resultado |
| --- | --- |
| `docker compose config --quiet` | Configuración válida |
| Contexto de construcción | 6.70 kB después de aplicar `.dockerignore` |
| Imagen de Flask | 248 MB |
| Archivos locales dentro de la imagen | No se encontraron `.env`, `.git`, `docs` ni `tests` |
| Contenedores | `gestor_incidencias_db` en `healthy` y `gestor_incidencias_web` en ejecución |
| `GET /salud` | HTTP 200 con `{"estado":"ok","servicio":"Flask"}` |
| Verificación de Flask de Uriel | Correcta |
| Pruebas end-to-end de Diego | 7 de 7 comprobaciones superadas |

Las pruebas end-to-end crearon una incidencia, comprobaron que aparecía en el listado, cambiaron su estado, rechazaron una prioridad inválida y la eliminaron. Al finalizar, el listado volvió a quedar vacío.

## Relación con los otros puntos

- **Punto 1 (Kevin):** el workflow se dispara con `push` a `main`, `pull_request` y `workflow_dispatch`; el checkout ya está en el archivo.
- **Punto 3 (Lina):** después de `docker compose up -d`, su bloque espera a que PostgreSQL esté `healthy` y comprueba el esquema.
- **Punto 4 (Uriel):** el script `scripts/verificar_flask_desplegado.py` se ejecuta cuando está presente en `main`, como ocurre después del PR #21.
- **Punto 5 (Diego):** las pruebas end-to-end se ejecutan contra los contenedores que este punto deja levantados.

## Decisiones y límites

- El despliegue es temporal: vive en el runner de GitHub Actions y se retira al final con `docker compose down -v`. No se publica en un servidor permanente.
- La contraseña de PostgreSQL se genera en cada ejecución con `openssl rand -hex 16`, se enmascara con `::add-mask::` y no se guarda en el repositorio.
- Se mantiene `flask run` como servidor de la aplicación porque el alcance de la entrega es la integración y el despliegue, no la operación en producción. Para un entorno real se cambiaría a Gunicorn o Waitress.
- El contenedor `web` declara `restart: always`. El punto 5 controla el contador de reinicios para que un arranque inestable no pase desapercibido.
- La advertencia sobre `gestor_incidencias_jenkins` como contenedor huérfano solo aparece en el equipo local, porque Jenkins se levanta con otro archivo Compose. En el runner no existe.

## Evidencias para el video

Capturas sugeridas en esta carpeta:

| Archivo | Qué debe mostrar |
| --- | --- |
| `01-dockerignore.png` | El archivo `.dockerignore` con las exclusiones principales |
| `02-bloque-workflow.png` | El bloque del punto 2 en `main.yml` |
| `03-build-actions.png` | El paso de construcción en una ejecución de GitHub Actions |
| `04-contenedores-actions.png` | `docker compose ps` o los contenedores del despliegue en los registros |
| `05-ejecucion-verde.png` | El workflow completo en verde |
| `06-artefacto.png` | El artefacto `resultados-despliegue` con los registros y resultados |

## Referencias

- Pull request del workflow base: <https://github.com/kmolano-dot/gestor-incidencias/pull/22>
- Pull request de la verificación de Flask: <https://github.com/kmolano-dot/gestor-incidencias/pull/21>
- Workflow: [`.github/workflows/main.yml`](../../../.github/workflows/main.yml)
- Configuración de Docker Compose: [`docker-compose.yaml`](../../../docker-compose.yaml)
