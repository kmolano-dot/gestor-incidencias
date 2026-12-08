# Configuración del workflow — Gestor de Incidencias

**Responsable:** Kevin Andrés Molano Gamarra
**Proyecto:** Gestor de Incidencias
**Entrega:** tercera (GitHub Actions) — punto 1
**Fecha de redacción:** 7 de diciembre de 2026
**Alcance:** definir cuándo se ejecuta el workflow de despliegue, con qué permisos, en qué máquina y con qué configuración común, para que los puntos 2 a 5 trabajen sobre una base estable.

## Punto de partida

El workflow de la tercera entrega es [`.github/workflows/main.yml`](../../../.github/workflows/main.yml). Llegó a `main` con el pull request [#22](https://github.com/kmolano-dot/gestor-incidencias/pull/22), en el que Diego dejó un bloque base para cada punto del reparto y pidió que cada responsable revisara y asumiera el suyo.

El bloque del punto 1 tenía los disparadores, el permiso de lectura, el grupo de concurrencia y el paso de `checkout`. Lo revisé completo, confirmé qué partes se mantenían y agregué lo que faltaba. Este documento explica cada decisión.

Mi punto es el primero de la cadena: no despliega ni prueba nada, pero todo lo demás depende de él. Si el workflow se dispara cuando no debe, tiene más permisos de los necesarios o corre en una máquina que cambia sin aviso, los cuatro puntos siguientes heredan el problema.

## Qué archivo es cuál

En `.github/workflows/` hay dos workflows activos con objetivos distintos:

| Archivo | Qué comprueba | Cómo |
| --- | --- | --- |
| [`pruebas.yml`](../../../.github/workflows/pruebas.yml) | El código | Pytest con Python 3.11 y 3.12 contra un PostgreSQL de pruebas |
| [`main.yml`](../../../.github/workflows/main.yml) | El sistema desplegado | Levanta Flask y PostgreSQL con Docker Compose y los prueba por HTTP |

Los dos se ejecutan en cada pull request. Jenkins sigue en el proyecto para las pruebas de código de la segunda entrega.

## Paso 1. Disparadores

```yaml
on:
  push:
    branches: [main]
    paths-ignore:
      - "docs/**"
      - "**/*.md"
      - "informe-integracion-continua.tex"
  pull_request:
    paths-ignore:
      - "docs/**"
      - "**/*.md"
      - "informe-integracion-continua.tex"
  workflow_dispatch:
```

| Disparador | Para qué |
| --- | --- |
| `pull_request` | Comprobar cada aporte antes de integrarlo a `main` |
| `push` a `main` | Comprobar el despliegue de lo que ya quedó integrado |
| `workflow_dispatch` | Lanzarlo a mano desde la pestaña **Actions**, por ejemplo para repetir una evidencia |

Los tres disparadores ya estaban. Agregué `paths-ignore`: si un cambio solo toca documentación (`docs/`, archivos `.md` o el informe en LaTeX), el workflow no se ejecuta. Esos archivos no forman parte del despliegue, así que levantar los contenedores no comprobaría nada nuevo. En este repositorio pasa seguido, porque cada pull request integrado se documenta en `docs/`.

Si un pull request mezcla documentación con cualquier otro archivo, el workflow sí se ejecuta.

## Paso 2. Permisos

```yaml
permissions:
  contents: read
```

El workflow solo necesita leer el código. Con este bloque, el token que GitHub entrega a la ejecución no puede escribir en el repositorio, ni comentar o modificar pull requests. Lo mantuve como estaba.

En el paso de `checkout` agregué `persist-credentials: false`. Por defecto, `actions/checkout` deja el token guardado en la configuración de git del runner para que los pasos siguientes puedan hacer `git push`. Aquí ningún paso lo necesita, y los pasos siguientes construyen imágenes y ejecutan scripts del repositorio, así que es mejor que el token no quede disponible.

## Paso 3. Concurrencia

```yaml
concurrency:
  group: despliegue-${{ github.ref }}
  cancel-in-progress: true
```

Si alguien sube dos commits seguidos a la misma rama, la ejecución anterior se cancela y solo termina la más reciente. El grupo incluye la rama (`github.ref`), de modo que las ejecuciones de ramas distintas no se cancelan entre sí. Lo mantuve como estaba.

## Paso 4. La máquina y la configuración común

```yaml
defaults:
  run:
    shell: bash

jobs:
  despliegue:
    runs-on: ubuntu-24.04
    timeout-minutes: 20
    env:
      POSTGRES_DB: gestor_incidencias
      POSTGRES_USER: postgres
      BASE_URL: http://127.0.0.1:5000
```

- **`runs-on: ubuntu-24.04`**. Antes decía `ubuntu-latest`, que GitHub cambia de versión sin aviso. Con una versión fija, las versiones de Docker, Docker Compose y Python del runner no cambian de un día para otro, y una ejecución que hoy pasa no falla mañana por una causa ajena al proyecto.
- **`shell: bash`**. Los bloques de los puntos 2 a 5 usan sintaxis de Bash (`for`, `[ ... ]`, `$( ... )`). Declararlo como valor por defecto lo deja explícito.
- **`timeout-minutes: 20`**. Una ejecución normal tarda pocos minutos. Si algo queda colgado, se corta a los veinte en lugar de consumir las seis horas del límite por defecto.
- **Variables comunes**. El nombre de la base, el usuario y la URL de la aplicación se definen una sola vez a nivel del job y los usan los bloques de todos los puntos.

Todo corre en un solo job porque cada job de GitHub Actions usa una máquina distinta: un despliegue levantado en un job no existiría en el siguiente.

## Paso 5. Pasos del punto 1

```yaml
- name: Descargar el codigo del repositorio
  uses: actions/checkout@v4
  with:
    persist-credentials: false

- name: Comprobar las herramientas del runner
  run: |
    docker --version
    docker compose version
    python3 --version
    curl --version | head -n 1

- name: Registrar el contexto de la ejecucion
  ...
```

| Paso | Qué hace | Por qué |
| --- | --- | --- |
| Descargar el código | Clona la rama o el pull request en el runner | Sin el código no hay nada que construir |
| Comprobar las herramientas | Muestra las versiones de Docker, Docker Compose, Python y curl | Los bloques siguientes dependen de las cuatro. Si falta alguna, el fallo aparece aquí con un mensaje claro y no a mitad del despliegue. Además deja registradas las versiones de cada ejecución |
| Registrar el contexto | Escribe en el resumen de la ejecución el evento, la rama, el commit, quién la lanzó y la versión del runner | El resumen queda como evidencia junto a los resultados del punto 5, sin tener que abrir los registros |

## Cómo comprobarlo

1. Abrir la pestaña **Actions** del repositorio y elegir **Despliegue y pruebas de despliegue**.
2. En la ejecución del pull request de este aporte, abrir el job y revisar los tres pasos del punto 1.
3. En la página de resumen de la ejecución, revisar la tabla **Contexto de la ejecución**.
4. Para probar la ejecución manual: botón **Run workflow**, elegir la rama y confirmar.
5. Para probar `paths-ignore`: un pull request que solo cambie archivos de `docs/` no debe iniciar este workflow.

## Evidencias

| Evidencia | Dónde verla |
| --- | --- |
| Archivo del workflow | [`.github/workflows/main.yml`](../../../.github/workflows/main.yml) |
| Ejecuciones del workflow | [Actions › Despliegue y pruebas de despliegue](https://github.com/kmolano-dot/gestor-incidencias/actions/workflows/main.yml) |
| Regla que protege `main` | Settings › Rules › Rulesets › «Proteger main mediante pull requests» |

## Relación con los demás puntos

| Punto | Responsable | Qué recibe del punto 1 |
| --- | --- | --- |
| 2 | Jorge | Código descargado, Docker comprobado y las variables `POSTGRES_DB` y `POSTGRES_USER` |
| 3 | Lina | Las mismas variables para consultar el esquema |
| 4 | Uriel | `BASE_URL` para verificar `/salud` |
| 5 | Diego | `BASE_URL`, el resumen de la ejecución ya iniciado y el permiso de solo lectura |
