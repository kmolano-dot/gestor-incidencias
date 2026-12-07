# Pruebas de despliegue y resultados finales — Gestor de Incidencias

**Responsable:** Diego Fernando Gaitán Avella
**Proyecto:** Gestor de Incidencias
**Entrega:** tercera (GitHub Actions) — punto 5
**Fecha de redacción:** 7 de diciembre de 2026
**Alcance:** comprobar que el despliegue hecho con GitHub Actions no solo arranque, sino que funcione de principio a fin, y consolidar los resultados de la entrega.

## Punto de partida

El reparto de la entrega quedó así:

| # | Punto | Responsable | Estado al redactar |
| --- | --- | --- | --- |
| 1 | Configuración del workflow | Kevin | Sin empezar: no hay ningún workflow de despliegue en ninguna rama |
| 2 | Construcción y despliegue con Docker | Jorge | Sin empezar |
| 3 | Comprobaciones de PostgreSQL | Lina | Sin empezar |
| 4 | Verificación del servicio Flask | Uriel | En el pull request [#21](https://github.com/kmolano-dot/gestor-incidencias/pull/21), pendiente de revisión |
| 5 | Pruebas de despliegue y resultados finales | Diego | Este documento |

Mi punto es el último de la cadena: comprueba lo que producen los anteriores. Antes de empezar revisé el estado real del repositorio para no trabajar sobre suposiciones. En `main` el único workflow es `pruebas.yml`, que es el mío de la primera entrega, y en las dieciocho ramas remotas no existe ningún workflow de despliegue. El punto 1 está vacío.

Para no quedarme bloqueado, construí la comprobación sobre lo que ya está integrado desde las entregas anteriores: el `dockerfile`, el `docker-compose.yaml` de Jorge, el esquema de Lina en `database/gestor_incidencias.sql` y la ruta `/salud` de Uriel.

## Un solo workflow y un solo job

Esta es la decisión de diseño que más condiciona el resultado, así que conviene explicarla.

La entrega se reparte en cinco puntos, pero eso no significa cinco archivos `.yml`. Los cinco puntos son partes de **un mismo workflow**, y además tienen que ir en **un mismo job**. La razón es técnica y no es cuestión de estilo: en GitHub Actions cada job corre en una máquina virtual distinta. Un despliegue levantado con `docker compose` en un job simplemente no existe en el siguiente, de modo que no habría nada que comprobar.

```
.github/workflows/main.yml
└── job: despliegue                     (una sola máquina)
    ├── Punto 1 (Kevin)  configuración, disparadores, checkout
    ├── Punto 2 (Jorge)  .env + docker compose up --build
    ├── Punto 3 (Lina)   esperar PostgreSQL + comprobar el esquema
    ├── Punto 4 (Uriel)  contenedor estable + verificar /salud
    └── Punto 5 (Diego)  pruebas end-to-end, persistencia, resultados
```

Cada bloque queda marcado con un comentario que indica a qué punto y a qué responsable corresponde, para que cada uno reconozca su parte y la mantenga.

El archivo se llama `main.yml` porque es el nombre que GitHub propone por defecto al crear un workflow desde su editor web. Así, si el punto 1 se crea desde ahí, ambos coinciden en el mismo archivo en lugar de producir dos.

Esta decisión coincide con lo que pide el propio autor del punto 4. En el pull request #21, Uriel deja como pendiente «integrar el script en el workflow de despliegue de GitHub Actions» y solicita al equipo «coordinar su incorporación al workflow de despliegue». Su archivo `laboratorio-verificacion-flask.yml` era su banco de pruebas, no el workflow definitivo.

## Qué comprueba esto y en qué se diferencia de lo que ya existía

Conviene separarlo, porque son tres cosas distintas:

| Comprobación | Qué valida | Dónde vive |
| --- | --- | --- |
| `pruebas.yml` (entrega 1) | Que el código pase las pruebas unitarias con Pytest | Ya en `main` |
| Verificación HTTP (punto 4) | Que el contenedor de Flask responda en `/salud` | Pull request #21 |
| **Pruebas de despliegue (punto 5)** | Que el despliegue completo —Flask y PostgreSQL comunicados— **opere**: cree, consulte, modifique y elimine datos reales | `main.yml` |

La diferencia está en la tercera fila. Un contenedor puede responder `/salud` con la base de datos caída, porque esa ruta no la consulta. Esta prueba sí atraviesa toda la aplicación hasta PostgreSQL y vuelve.

## Paso 1. Preparar la rama de trabajo

```bash
git switch main
git pull origin main
git switch -c test/pruebas-despliegue
```

## Paso 2. Resolver el problema del archivo .env

`docker-compose.yaml` lee sus credenciales con `env_file: .env`, y `.env` está en `.gitignore`, como debe estar. En un runner de GitHub Actions ese archivo no existe, así que `docker compose up` no arranca. Es el primer obstáculo real de cualquier despliegue automatizado de este proyecto.

Lo resolví generando el `.env` en el propio runner, con una contraseña aleatoria distinta en cada ejecución:

```yaml
CLAVE="$(openssl rand -hex 16)"
echo "::add-mask::${CLAVE}"
```

Elegí esto en lugar de guardar la contraseña como *secret* del repositorio por dos razones: la base de datos de esta prueba es un contenedor temporal que se destruye al terminar y nunca tiene datos reales, y así no hay ninguna credencial que mantener ni rotar. El `add-mask` evita que la clave aparezca en los registros aunque algún comando la imprima.

## Paso 3. Escoger el disparador

```yaml
on:
  push:
    branches: [main]
  pull_request:
  workflow_dispatch:
```

Este detalle vale la pena explicarlo porque es un error fácil de cometer, y de hecho está presente en el archivo de laboratorio del punto 4: ese workflow se dispara solo con `push` a su propia rama de trabajo, así que al integrarse en `main` dejaría de ejecutarse para siempre.

Con `push` a `main` más `pull_request`, la comprobación sigue viva después del *merge* y además revisa cada pull request antes de integrarlo, que es cuando de verdad sirve. El `workflow_dispatch` permite lanzarla a mano durante la sustentación.

Agregué también un grupo de concurrencia, para que dos ejecuciones de la misma rama no despliguen a la vez:

```yaml
concurrency:
  group: despliegue-${{ github.ref }}
  cancel-in-progress: true
```

## Paso 4. Esperar a que la base de datos esté lista

PostgreSQL tarda unos segundos en aceptar conexiones. Ya me había pasado en la entrega anterior con Jenkins: sin una espera explícita, el pipeline fallaba unas veces sí y otras no según qué servicio arrancara primero.

Aquí la espera consulta el `healthcheck` que Jorge ya dejó definido en el `docker-compose.yaml`, hasta treinta intentos cada dos segundos.

## Paso 5. Comprobar que el esquema se cargó

El esquema de Lina se carga por `docker-entrypoint-initdb.d`, que solo se ejecuta cuando el volumen está vacío. Como el runner siempre parte limpio, eso se cumple, pero quise dejarlo comprobado y no supuesto: el workflow consulta la estructura de la tabla y cuenta sus restricciones.

## Paso 6. Detectar un arranque inestable

`docker-compose.yaml` declara `restart: always` en el servicio web. Eso está bien en producción, pero en una prueba automática es una trampa: si Flask se cae al arrancar, Docker lo reinicia en bucle y `docker ps` lo sigue mostrando «activo», así que el workflow podría pasar en verde con la aplicación rota.

Para cubrirlo, se comprueba el contador de reinicios antes y después de las pruebas:

```bash
reinicios="$(docker inspect -f '{{.RestartCount}}' gestor_incidencias_web)"
```

Si es distinto de cero, la ejecución falla. Preferí resolverlo desde la comprobación en lugar de modificar el `docker-compose.yaml` de Jorge, para no cambiar el comportamiento del despliegue que él definió.

## Paso 7. Reutilizar la verificación del punto 4

El bloque del punto 4 llama al script de Uriel en lugar de duplicar la verificación, y tolera que todavía no esté integrado en `main`:

```bash
if [ -f scripts/verificar_flask_desplegado.py ]; then
  FLASK_BASE_URL="${BASE_URL}" python3 scripts/verificar_flask_desplegado.py
else
  echo "scripts/verificar_flask_desplegado.py aun no esta integrado en main."
fi
```

Con esto queda resuelto el pendiente que Uriel dejó anotado en su pull request.

## Paso 8. Las pruebas end-to-end

El script `scripts/verificar_despliegue.py` recorre la aplicación por HTTP, como lo haría una persona usándola. No usa dependencias externas —solo la biblioteca estándar— para no instalar nada en el runner.

| # | Comprobación | Qué demuestra |
| --- | --- | --- |
| 1 | `/salud` responde 200 con el JSON esperado | El servicio está en pie |
| 2 | `GET /` responde 200 | La interfaz se renderiza leyendo PostgreSQL |
| 3 | `POST /incidencias` responde 302 | La creación funciona y redirige |
| 4 | La incidencia aparece en el listado | El dato dio la vuelta completa: aplicación, base de datos e interfaz |
| 5 | `POST .../estado` cambia a «Resuelta» | La actualización se refleja |
| 6 | Una prioridad inválida devuelve 400 | El despliegue valida, no solo responde |
| 7 | `POST .../eliminar` retira la incidencia | El borrado funciona y limpia lo que creó la prueba |

Para identificar la incidencia recién creada, el script compara los identificadores del listado antes y después de crearla, en lugar de suponer que el primer identificador será `1`. Así la prueba funciona igual si la base ya tiene datos.

Después de ese recorrido, un paso aparte crea una incidencia con `curl` y la busca directamente en PostgreSQL con `psql`. Esto cierra el círculo: comprueba que el dato llegó a la base, y no solo que la aplicación dijo que sí.

## Paso 9. Publicar los resultados

El script escribe `resultados-despliegue.json` y `resultados-despliegue.md`. El workflow vuelca el segundo en el resumen de la ejecución con `$GITHUB_STEP_SUMMARY`, de modo que los resultados se leen en la propia página de Actions sin abrir los registros, y guarda como artefacto los registros de los contenedores junto con los dos archivos de resultados.

Cuando algo falla, el paso de recolección se ejecuta igual —`if: always()`— y recoge `docker compose logs`, que es lo que hace falta para entender el fallo.

## Comprobación previa fuera de GitHub Actions

Antes de llevarlo al repositorio ejecuté el script contra la aplicación real, con PostgreSQL y Flask levantados, para no subir una prueba sin verificar.

| Dato | Valor |
| --- | --- |
| Comprobaciones superadas | 7 de 7 |
| Código de salida | 0 |
| Esquema cargado | 7 columnas, 12 restricciones |
| Paso de persistencia | la incidencia creada con `curl` apareció en PostgreSQL |

También comprobé la ruta de fallo, que es la que de verdad importa en una prueba: con el servicio caído, el script termina con código de salida 1, de modo que la ejecución queda en rojo y no pasa desapercibida.

## Verificación completa con Docker Desktop

Para no dejar los pasos de Docker Compose solo razonados, preparé el script `verificar-despliegue-local.ps1`, que ejecuta los mismos doce pasos del workflow contra Docker Desktop y deja un registro. El despliegue se levantó de cero, con la imagen `postgres:18-alpine` descargada en el momento.

| Paso | Resultado |
| --- | --- |
| Docker Desktop responde | servidor Docker 29.5.2 |
| Docker Compose disponible | compose 5.1.3 |
| Construir y levantar el despliegue | código de salida 0 |
| PostgreSQL acepta conexiones | estado `healthy` |
| El esquema se cargó en el despliegue | 7 columnas, 12 restricciones |
| El contenedor web arrancó estable | `running`, 0 reinicios |
| Flask responde en `/salud` | `{"estado":"ok","servicio":"Flask"}` |
| Pruebas end-to-end | 7 de 7, código de salida 0 |
| Los datos llegan a PostgreSQL | 1 fila encontrada |
| El despliegue sigue estable al terminar | 0 reinicios |

**12 de 12 pasos correctos.** La base arrancó vacía y el identificador de la incidencia de prueba fue el 1, lo que confirma que el esquema se cargó limpio en un volumen nuevo.

![Figura 1. Contenedores del despliegue en ejecución](01-contenedores-activos.png)

*Figura 1. Docker Desktop con el motor activo y los dos contenedores del proyecto `gestor-despliegue-ci` en ejecución: `gestor_incidencias_db` sobre `postgres:18-alpine` y `gestor_incidencias_web` construido desde el `dockerfile` del repositorio.*

![Figura 2. Esquema cargado y resumen de la verificación](02-esquema-postgresql.png)

*Figura 2. La tabla `incidencias` dentro del contenedor, con sus siete columnas, los tres índices, las cuatro restricciones CHECK y el trigger de fecha. Encima, el cierre del resumen de la verificación.*

![Figura 3. La aplicación desplegada en funcionamiento](03-aplicacion-funcionando.png)

*Figura 3. La aplicación respondiendo en `localhost:5000`, mostrando la incidencia que creó el paso de persistencia. Confirma que el despliegue no solo responde, sino que lee y escribe en PostgreSQL.*

![Figura 4. Resumen de los doce pasos](04-verificacion-12-pasos.png)

*Figura 4. Los doce pasos de la verificación en estado correcto.*

![Figura 5. Registro de peticiones del contenedor web](05-log-peticiones-flask.png)

*Figura 5. El registro de Flask visto desde Docker Desktop. Se distingue la secuencia completa de las pruebas: `200` en `/salud` y en el listado, `302` al crear, cambiar estado y eliminar, y un `400` al rechazar una prioridad inválida.*

Durante esta comprobación apareció un fallo real en el propio script: el filtro `name=` de Docker busca por subcadena, de modo que al buscar `gestor_incidencias_db` también encontraba el contenedor `gestor_incidencias_db_pruebas` de la entrega anterior y abortaba sin motivo. Se corrigió comparando los nombres exactos.

Una observación que surgió de la misma prueba: `database/gestor_incidencias.sql` es un volcado de PostgreSQL 18 y contiene instrucciones que las versiones anteriores no reconocen, como `transaction_timeout`. En el despliegue no causa problema porque `docker-compose.yaml` usa `postgres:18-alpine`, y en `pruebas.yml` tampoco porque `conftest.py` filtra esas líneas. Conviene saberlo antes de cambiar la versión de la imagen.

## Resultados en GitHub Actions

El workflow se ejecutó por primera vez al abrir el pull request [#22](https://github.com/kmolano-dot/gestor-incidencias/pull/22), porque el disparador incluye `pull_request`.

| Dato | Valor |
| --- | --- |
| Ejecución | #1, correcta |
| Disparada por | el pull request #22, sobre el commit `22e07eb` |
| Duración | 45 segundos en total, 41 el job |
| Comprobaciones superadas | 7 de 7 |
| Artefactos | `resultados-despliegue`, 3.37 KB |

![Figura 6. La ejecución del workflow en GitHub Actions](06-workflow-ejecutado.png)

*Figura 6. La ejecución marcada como correcta, con su duración y el artefacto producido. El workflow se identifica como `main.yml` disparado por `pull_request`.*

![Figura 7. Resumen de resultados publicado por el workflow](08-resumen-resultados.png)

*Figura 7. La tabla que el workflow publica con `$GITHUB_STEP_SUMMARY`, legible desde la propia página de Actions sin abrir los registros. Las siete comprobaciones en correcto.*

![Figura 8. Artefactos y anotaciones de la ejecución](09-artefactos.png)

*Figura 8. El artefacto `resultados-despliegue` con los registros de los contenedores y los dos archivos de resultados.*

![Figura 9. Los checks del pull request](11-pull-request.png)

*Figura 9. Los tres checks en verde sobre el pull request: el despliegue de esta entrega y las dos ejecuciones de Pytest de la primera.*

El detalle que confirma que el despliegue partió limpio en el runner es `identificadores nuevos: [1]`: la base arrancó vacía y el esquema se cargó desde cero, igual que en la comprobación local.

La ejecución dejó una advertencia que conviene anotar, aunque no es un fallo:

> Node.js 20 is deprecated. The following actions target Node.js 20 but are being forced to run on Node.js 24: `actions/checkout@v4`, `actions/upload-artifact@v4`.

Afecta igualmente a `pruebas.yml`, que usa esas mismas acciones. Hoy no rompe nada porque GitHub las ejecuta sobre Node 24, pero cuando se retire el soporte habrá que subirlas a `@v5`.

Quedan dos evidencias opcionales por recoger:

| Archivo | Captura |
| --- | --- |
| `07-pasos-despliegue.png` | Los pasos del job desplegados, con el despliegue levantado en el runner |
| `10-ejecucion-en-rojo.png` | Una ejecución fallida, provocada a propósito, para evidenciar que la prueba detecta errores |

### Evidencias ya recogidas

Las figuras 1 a 5 corresponden a la verificación con Docker Desktop y están en esta carpeta:

| Archivo | Qué demuestra |
| --- | --- |
| `01-contenedores-activos.png` | El despliegue levantado y estable |
| `02-esquema-postgresql.png` | El esquema de la base cargado dentro del contenedor |
| `03-aplicacion-funcionando.png` | La aplicación operando contra PostgreSQL |
| `04-verificacion-12-pasos.png` | Los doce pasos de la verificación en correcto |
| `05-log-peticiones-flask.png` | La secuencia de peticiones, con el rechazo de datos inválidos |

Estas evidencian el despliegue, no la ejecución en GitHub Actions, que es lo que queda pendiente.

## Hallazgos para el equipo

Cinco cosas que conviene resolver antes de la sustentación:

1. **Hay que acordar un único workflow y su nombre.** Si cada punto crea su propio `.yml`, la entrega queda con varios workflows haciendo partes de lo mismo, y los puntos 2 a 5 dejan de poder comprobarse entre sí, porque cada job corre en una máquina distinta. Aquí se propone `main.yml`.
2. **El pull request #21 trae dos archivos, no solo el script.** Incluye también `laboratorio-verificacion-flask.yml`. Si se integra tal cual junto con esta rama, `main` queda con dos workflows de la tercera entrega. Lo razonable es integrar el #21 primero, para que el script quede con la autoría de Uriel, y retirar el archivo de laboratorio al consolidar, avisándole.
3. **`docker compose up` necesita que alguien genere el `.env`.** Cualquier workflow que despliegue tiene que crearlo primero; aquí queda resuelto y el paso se puede reutilizar.
4. **`restart: always` puede ocultar una aplicación caída.** Queda cubierto con el contador de reinicios, pero vale tenerlo presente al revisar otros workflows.
5. **El enunciado pide más de lo que cubre este reparto.** El documento del módulo menciona Travis CI y Codeship además de los contenedores y Jenkins, y pide un documento consolidado con el historial de cambios, las sugerencias de solución de problemas, las responsabilidades y las opiniones. GitHub Actions cubre el papel de Travis CI, pero Codeship y ese documento consolidado no tienen responsable asignado.

6. **El contenedor sirve la aplicación con el servidor de desarrollo de Flask.** El `dockerfile` termina en `CMD ["flask", "run"]`, y en los registros del despliegue aparece el aviso de Flask: *This is a development server. Do not use it in a production deployment.* Para esta entrega funciona y no invalida nada, pero en una entrega cuyo tema es el despliegue conviene tener la respuesta preparada: lo habitual sería servirla con Gunicorn o Waitress. Es decisión del punto 2.

Queda además una deuda de documentación ajena a este punto: los pull requests #18 y #19 están integrados en `main` sin su carpeta en `docs/`, y los #20 y #21 siguen abiertos. Por eso esta carpeta se nombró sin número, para no ocupar un prefijo que la secuencia de pull requests ya tiene comprometido.

## Límites de este punto

- El workflow quedó comprobado en el runner con la ejecución #1, pero sobre los bloques base de los puntos 1 a 4. Cuando sus responsables los asuman, conviene repetir la ejecución y actualizar estos resultados.
- El despliegue que se comprueba es el del runner, temporal y sin datos reales. No hay despliegue a un servidor permanente.
- La prueba cubre las operaciones de la aplicación por HTTP. No mide rendimiento ni concurrencia.
- Los bloques de los puntos 1 a 4 están escritos como base para que el workflow funcione y pueda probarse. Cada responsable debe revisarlos y asumirlos; no pretenden sustituir su trabajo.

## Seguridad

No se agrega ninguna credencial al repositorio. La contraseña de PostgreSQL se genera aleatoria en cada ejecución, se marca con `add-mask` para que no aparezca en los registros y desaparece con el contenedor. El workflow declara `permissions: contents: read`, el permiso mínimo que necesita. El paso final retira el despliegue con `docker compose down -v`, de modo que no queda ningún volumen con datos.
