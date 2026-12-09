# Comprobaciones de PostgreSQL — Tercera entrega

**Responsable:** Jorge Silva Álvarez (`Jandresi`)  
**Punto original del reparto:** Lina Bedoya Peña (asumido por Jorge ante su ausencia)  
**Proyecto:** Gestor de Incidencias  
**Entrega:** tercera (GitHub Actions) — punto 3  
**Fecha:** 8 de diciembre de 2026  
**Alcance:** comprobar que PostgreSQL esté disponible y que el esquema se haya cargado completo dentro del despliegue.

## Contexto

El punto 3 recibe el despliegue que deja levantado el punto 2 y comprueba la base de datos antes de que los demás puntos verifiquen Flask y el recorrido completo de la aplicación. En el workflow base del PR #22 el bloque solo ejecutaba `\d public.incidencias` y contaba restricciones. Eso servía como evidencia visual, pero no como comprobación: si faltaba una columna o una restricción, el paso podía terminar en verde.

En este aporte se reemplazó ese bloque por un script SQL con verificaciones reales. El script se ejecuta con `ON_ERROR_STOP=1` y lanza una excepción si el esquema no coincide con el esperado. Así, el workflow se detiene antes de que los puntos 4 y 5 trabajen sobre una base incompleta.

El reparto original asignaba este punto a Lina Bedoya Peña. Ante su ausencia, Jorge asumió el cierre para que la entrega quedara completa. Esta nota deja explícito el cambio de responsabilidad.

## Qué se hizo

- Se agregó `scripts/verificar_postgresql.sql` con un bloque `DO` que reúne las comprobaciones.
- Se reemplazó el paso del workflow que solo imprimía la estructura por la ejecución del script.
- Se mantuvo la espera de PostgreSQL en estado `healthy` antes de ejecutar las comprobaciones.
- Se documentaron los resultados locales y el procedimiento para repetir la prueba.

El paso del workflow quedó así:

```yaml
- name: Comprobar la estructura del esquema
  run: |
    docker compose exec -T db psql -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" \
      -v ON_ERROR_STOP=1 < scripts/verificar_postgresql.sql
```

La opción `-T` evita que Docker Compose intente abrir una terminal interactiva. `ON_ERROR_STOP=1` detiene `psql` en el primer error. El archivo se pasa por la entrada estándar, por eso se usa `<`.

## Qué comprueba el script

El script verifica la base, el esquema y los objetos que crea `database/gestor_incidencias.sql`:

- que PostgreSQL sea versión 18 o superior;
- que exista la tabla `public.incidencias`;
- que tenga exactamente las siete columnas esperadas, en el orden del esquema;
- que `id` sea `bigint NOT NULL GENERATED ALWAYS AS IDENTITY`;
- que `titulo` sea `varchar(150) NOT NULL`;
- que `descripcion` sea `text NOT NULL`;
- que `prioridad` sea `varchar(10) NOT NULL DEFAULT 'Media'`;
- que `estado` sea `varchar(20) NOT NULL DEFAULT 'Pendiente'`;
- que `fecha_creacion` y `fecha_actualizacion` sean `timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`;
- que exista la clave primaria `incidencias_pkey`;
- que existan las cuatro restricciones `chk_incidencias_*`;
- que existan los índices `idx_incidencias_estado`, `idx_incidencias_prioridad` e `incidencias_pkey`;
- que el identificador tenga su secuencia;
- que exista la función `actualizar_fecha_incidencia`;
- que el trigger `trg_actualizar_fecha_incidencia` exista y esté habilitado.

Al final imprime `\d public.incidencias`, de modo que la estructura completa queda en el registro de la ejecución.

## Resultados locales

La comprobación se ejecutó contra el despliegue local con Docker Desktop. El script terminó con código 0.

| Comprobación | Resultado |
| --- | --- |
| Base de datos | `gestor_incidencias` |
| Usuario | `postgres` |
| Versión de PostgreSQL | 18.6 |
| Tabla `public.incidencias` | Encontrada |
| Columnas | 7, en el orden esperado |
| Clave primaria | `incidencias_pkey` |
| Restricciones `CHECK` | 4 |
| Índices | `idx_incidencias_estado`, `idx_incidencias_prioridad`, `incidencias_pkey` |
| Secuencia | Encontrada |
| Trigger | `trg_actualizar_fecha_incidencia`, habilitado |
| Código de salida | 0 |

La salida de `\d public.incidencias` mostró las siete columnas, los tres índices, las cuatro restricciones y el trigger. Después de la comprobación se ejecutaron el script de verificación de Flask y las pruebas end-to-end de Diego; las siete comprobaciones siguieron pasando.

También se comprobó la ruta de fallo en una base temporal. Se cargó el esquema, se eliminó la restricción `chk_incidencias_estado` y se ejecutó el script. El resultado fue código de salida 3 y el mensaje:

```text
ERROR: Fallaron las comprobaciones de PostgreSQL:
falta la restriccion chk_incidencias_estado;
no hay exactamente cuatro restricciones CHECK
```

Eso confirma que el script no solo imprime la estructura: detiene el workflow cuando el esquema está incompleto.

## Resultados en GitHub Actions

El pull request [#25](https://github.com/kmolano-dot/gestor-incidencias/pull/25) disparó el workflow con el evento `pull_request`. La ejecución [#10](https://github.com/kmolano-dot/gestor-incidencias/actions/runs/48194476137) terminó correctamente en 51 segundos.

| Comprobación | Resultado |
| --- | --- |
| Paso “Esperar a que PostgreSQL acepte conexiones” | Correcto; la base quedó `healthy` |
| Paso “Comprobar la estructura del esquema” | Correcto; se imprimieron los `NOTICE` y el `\d` |
| Versión de PostgreSQL en el runner | 18.7 |
| Job completo | Todos los pasos en verde |
| Pruebas end-to-end | 7 de 7 |
| Checks del pull request | Despliegue y Pytest 3.11/3.12 en verde |

El script se ejecutó después del despliegue y antes de las verificaciones de Flask y de las pruebas end-to-end. La captura del paso de estructura muestra la tabla, las siete columnas, la clave primaria, las cuatro restricciones, los índices, la secuencia y el trigger.

## Problemas encontrados y soluciones

| Problema | Causa | Solución |
| --- | --- | --- |
| El bloque anterior no fallaba si el esquema estaba mal | Solo imprimía `\d` y contaba restricciones | Se reemplazó por un script con `RAISE EXCEPTION` y `ON_ERROR_STOP=1` |
| `psql` no leía el archivo en PowerShell | PowerShell no interpreta `<` como redirección | En local se usó `cmd /c`; en el workflow se usa Bash, donde la redirección funciona |
| La base tarda en aceptar conexiones | PostgreSQL necesita inicializar el volumen | Se mantuvo el `healthcheck` y la espera explícita antes del script |
| El esquema solo se carga con el volumen vacío | `docker-entrypoint-initdb.d` se ejecuta en la primera inicialización | En local se usa `docker compose down -v` para reproducir el despliegue desde cero; el runner siempre parte limpio |
| El esquema es un volcado de PostgreSQL 18 | La imagen del despliegue usa `postgres:18-alpine` | El script exige versión 18 o superior; las pruebas de Pytest usan PostgreSQL 16 y el `conftest.py` filtra las líneas incompatibles |

## Relación con los otros puntos

- **Punto 2 (Docker):** deja PostgreSQL y Flask levantados. Sin ese despliegue no hay base que comprobar.
- **Punto 3 (este):** verifica que la base esté disponible y que el esquema se haya cargado.
- **Punto 4 (Flask):** comprueba que el servicio web esté estable y que `/salud` responda.
- **Punto 5 (pruebas end-to-end):** recorre la aplicación y comprueba que los datos lleguen realmente a PostgreSQL.

La comprobación del esquema no reemplaza las pruebas de Flask ni las pruebas end-to-end. Cada punto cubre una capa distinta.

## Límites

- Verifica la estructura de la base, no el recorrido completo de la aplicación.
- No mide rendimiento ni concurrencia.
- Está atada al esquema actual: si se agrega una columna, se cambia un tipo o se renombra una restricción, hay que actualizar el script.
- Asume que el despliegue usa PostgreSQL 18, que es la versión del volcado y de la imagen de `docker-compose.yaml`.

## Evidencias

Las capturas van en `docs/entrega3-github-actions/jorge/`:

| Figura | Archivo sugerido | Qué muestra |
| --- | --- | --- |
| K | `07-verificar_postgresql.png` | El script `verificar_postgresql.sql` |
| L | `08-bloque-workflow-comprobaciones-sql.png` | El bloque del punto 3 en `main.yml` |
| M | `09-resultado-local.png` | La salida local del script o de `\d` |
| N | `10-espera-actions.png` | El paso de espera de PostgreSQL en Actions |
| O | `11-esquema-actions.png` | El paso de estructura con los `NOTICE` |
| P | `12-pr-checks.png` | El workflow completo y los checks del PR |

## Referencias

- Esquema original: [PR #3](https://github.com/kmolano-dot/gestor-incidencias/pull/3)
- Workflow base: [PR #22](https://github.com/kmolano-dot/gestor-incidencias/pull/22)
- Documentación de PostgreSQL: https://www.postgresql.org/docs/
- Configuración de Docker Compose: [`docker-compose.yaml`](../../../docker-compose.yaml)
- Workflow: [`.github/workflows/main.yml`](../../../.github/workflows/main.yml)
