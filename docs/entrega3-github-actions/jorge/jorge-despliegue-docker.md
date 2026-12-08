# Construcción y despliegue con Docker — Tercera entrega

**Responsable:** Jorge Silva Álvarez (`Jandresi`)  
**Proyecto:** Gestor de Incidencias  
**Entrega:** tercera (GitHub Actions) — punto 2  
**Fecha de redacción:** 8 de diciembre de 2026  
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

## Resultados en GitHub Actions

El pull request [#24](https://github.com/kmolano-dot/gestor-incidencias/pull/24) disparó el workflow con el evento `pull_request`. La ejecución [#5](https://github.com/kmolano-dot/gestor-incidencias/actions/runs/48083954667) terminó correctamente en 46 segundos.

| Comprobación | Resultado |
| --- | --- |
| Workflow | `Despliegue y pruebas de despliegue` |
| Disparador | `pull_request` sobre `feature/despliegue-docker` |
| Job | Correcto, todos los pasos en verde |
| Contexto de construcción | 23.20 kB, con `load .dockerignore` visible |
| Archivos locales dentro de la imagen | No se encontraron |
| Contenedores del runner | `gestor_incidencias_db` en `healthy` y `gestor_incidencias_web` arriba |
| Pruebas end-to-end | 7 de 7 |
| Artefacto | `resultados-despliegue` |

La captura de los contenedores corresponde al paso **“Levantar los contenedores del despliegue”**, que imprime `docker compose ps` y `docker compose images`. La captura del workflow completo muestra todos los pasos en verde.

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

## Evidencias

Las capturas están en esta carpeta y corresponden a la ejecución del pull request #24.

### 1. Archivo `.dockerignore`

![Figura 1. Archivo .dockerignore](01-dockerignore.png)

El archivo excluye credenciales, entornos locales, artefactos de pruebas, documentación y archivos de automatización del contexto de construcción.

### 2. Bloque del punto 2

![Figura 2. Bloque del punto 2 en main.yml](02-bloque-workflow.png)

El bloque genera el `.env`, valida la configuración, construye la imagen, comprueba que no entraron archivos locales y levanta los contenedores. La captura se corta antes de `docker compose ps` e `docker compose images`; esos comandos se ven ejecutados en la figura 4.

### 3. Construcción en GitHub Actions

![Figura 3. Paso de construcción en GitHub Actions](03-build-actions.png)

El paso **“Construir las imagenes del despliegue”** muestra `load .dockerignore`, el contexto de construcción y el inicio de la imagen. La ejecución completa, con todos los pasos en verde, se ve en la figura 5.

### 4. Contenedores del despliegue

![Figura 4. Contenedores del despliegue en el runner](04-contenedores-desde-actions.png)

El paso **“Levantar los contenedores del despliegue”** imprime `docker compose ps` y `docker compose images`. PostgreSQL aparece en `healthy` y Flask en ejecución dentro del runner.

### 5. Workflow completo

![Figura 5. Workflow completo en verde](05-workflow-completamente-ejecutado.png)

Todos los pasos del job terminaron correctamente, desde la generación del `.env` hasta la retirada del despliegue.

### 6. Resultados del artefacto

![Figura 6. Resultados del artefacto](06-artefacto-resultados-despliegue.png)

Contenido de `resultados-despliegue.json`: 7 de 7 comprobaciones superadas y resultado `correcto`.

## Referencias

- Pull request de este aporte: <https://github.com/kmolano-dot/gestor-incidencias/pull/24>
- Ejecución en GitHub Actions: <https://github.com/kmolano-dot/gestor-incidencias/actions/runs/48083954667>
- Pull request del workflow base: <https://github.com/kmolano-dot/gestor-incidencias/pull/22>
- Pull request de la verificación de Flask: <https://github.com/kmolano-dot/gestor-incidencias/pull/21>
- Workflow: [`.github/workflows/main.yml`](../../../.github/workflows/main.yml)
- Configuración de Docker Compose: [`docker-compose.yaml`](../../../docker-compose.yaml)
