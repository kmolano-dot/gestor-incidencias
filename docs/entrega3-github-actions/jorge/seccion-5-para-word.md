# 5. Comprobaciones de PostgreSQL

Este punto es el tercero de la cadena. Recibe el despliegue que dejó levantado el punto 2 y comprueba que PostgreSQL esté disponible y que el esquema se haya cargado completo. No se queda en mirar que el contenedor esté encendido: verifica la estructura real de la base y falla si falta una columna, una restricción, un índice, la secuencia o el trigger.

## 5.1. Qué se comprueba

La primera comprobación es que PostgreSQL acepte conexiones. El archivo de composición ya define un `healthcheck` con `pg_isready`, y el workflow espera a que el contenedor esté en estado `healthy`. Esa espera es necesaria porque la base tarda unos segundos en inicializarse y, sin ella, el proceso podía fallar según qué servicio arrancara primero.

La segunda comprobación es el esquema. El archivo `database/gestor_incidencias.sql` crea la tabla `public.incidencias` con siete columnas, una clave primaria, cuatro restricciones `CHECK`, dos índices de búsqueda, una secuencia para el identificador y un trigger que actualiza la fecha de modificación. El workflow debe confirmar que todo eso existe después de que el volumen se inicialice.

La versión de PostgreSQL también importa. El despliegue usa `postgres:18-alpine` porque el esquema es un volcado de PostgreSQL 18; por eso la comprobación exige una versión 18 o superior. Si alguien cambia la imagen por una versión anterior, el workflow lo detecta antes de que la aplicación falle.

## 5.2. El script de verificación

La comprobación se concentró en `scripts/verificar_postgresql.sql`. El script se ejecuta con `psql`, `ON_ERROR_STOP=1` y un bloque `DO` que reúne las verificaciones. Si alguna condición no se cumple, lanza una excepción y el paso termina con error.

El script revisa:

- Que exista la tabla `public.incidencias`;
- Que tenga exactamente las siete columnas esperadas, en el orden del esquema;
- Que `id` sea `bigint`, `NOT NULL` y `GENERATED ALWAYS AS IDENTITY`;
- Que `titulo` sea `varchar(150) NOT NULL`;
- Que `descripcion` sea `text NOT NULL`;
- Que `prioridad` sea `varchar(10) NOT NULL DEFAULT 'Media'`;
- Que `estado` sea `varchar(20) NOT NULL DEFAULT 'Pendiente'`;
- Que las dos fechas sean `timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`;
- Que exista la clave primaria `incidencias_pkey`;
- Que existan las cuatro restricciones `chk_incidencias_*`;
- Que existan los índices `idx_incidencias_estado`, `idx_incidencias_prioridad` e `incidencias_pkey`;
- Que el identificador tenga su secuencia;
- Que exista la función `actualizar_fecha_incidencia` y el trigger `trg_actualizar_fecha_incidencia` esté habilitado.

Al final, el script imprime la estructura de la tabla con `\d public.incidencias`, de modo que la evidencia queda en el registro de la ejecución.

[ESPACIO PARA CAPTURA K: archivo scripts/verificar_postgresql.sql con las comprobaciones principales]

Figura K. Script `verificar_postgresql.sql` con las comprobaciones de tabla, columnas, restricciones, índices, secuencia y trigger.

## 5.3. Cómo se integra en el workflow

El punto 3 quedó dentro de `.github/workflows/main.yml`, después de que el punto 2 levanta los contenedores. Tiene dos pasos. El primero espera a que PostgreSQL esté `healthy`; el segundo ejecuta el script con:

```bash
docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" \
  -v ON_ERROR_STOP=1 < scripts/verificar_postgresql.sql
```

La opción `-T` evita que Docker Compose intente abrir una terminal interactiva, necesaria porque el script se pasa por la entrada estándar. `ON_ERROR_STOP=1` hace que `psql` se detenga en el primer error. Si el esquema no coincide, la ejecución no sigue con los puntos 4 y 5.

Antes, el workflow solo imprimía la estructura de la tabla y contaba restricciones. Eso servía como evidencia visual, pero no como comprobación: si faltaba una columna, el paso podía terminar en verde. El script convierte esa salida en una verificación real.

[ESPACIO PARA CAPTURA L: bloque del punto 3 en main.yml, con la espera y la ejecución del script]

Figura L. Bloque del punto 3 en `main.yml`, con la espera de PostgreSQL y la ejecución del script de verificación.

## 5.4. Resultados locales

La comprobación se ejecutó contra el despliegue local con Docker Desktop. El script terminó con código 0 y mostró:

- base de datos `gestor_incidencias`, usuario `postgres`;
- PostgreSQL 18.6;
- tabla `public.incidencias` encontrada;
- las siete columnas esperadas;
- la clave primaria `incidencias_pkey`;
- las cuatro restricciones `CHECK`;
- los índices de estado, prioridad y clave primaria;
- la secuencia del identificador;
- el trigger `trg_actualizar_fecha_incidencia` habilitado.

La salida de `\d public.incidencias` mostró las siete columnas, los tres índices, las cuatro restricciones y el trigger. Después de esta comprobación se ejecutaron las pruebas de Flask y las pruebas end-to-end de Diego; las siete comprobaciones siguieron pasando.

También se probó la ruta de fallo en una base temporal. Se eliminó la restricción `chk_incidencias_estado` y el script terminó con código 3, reportando la restricción faltante. Eso demuestra que la comprobación detiene el workflow cuando el esquema está incompleto.

[ESPACIO PARA CAPTURA M: salida local del script o de \d public.incidencias con las comprobaciones]

Figura M. Resultado local de la comprobación del esquema, con las columnas, los índices, las restricciones y el trigger de la tabla.

## 5.5. Resultados en GitHub Actions

El pull request de esta sección dispara el mismo workflow de la tercera entrega. En la ejecución se ven dos pasos: **“Esperar a que PostgreSQL acepte conexiones”** y **“Comprobar la estructura del esquema”**. El segundo imprime los avisos de cada comprobación y la estructura de la tabla.

[ESPACIO PARA CAPTURA N: paso "Esperar a que PostgreSQL acepte conexiones" en verde]

Figura N. Paso de espera de PostgreSQL en GitHub Actions, con el contenedor en estado `healthy`.

[ESPACIO PARA CAPTURA O: paso "Comprobar la estructura del esquema" con los NOTICE y la salida de \d]

Figura O. Paso de comprobación del esquema en GitHub Actions, con los avisos de las columnas, restricciones, índices, secuencia y trigger.

[ESPACIO PARA CAPTURA P: workflow completo en verde y checks del pull request]

Figura P. Workflow completo en verde y comprobaciones del pull request de la sección.

El pull request número 25 disparó la ejecución número 10, que terminó correctamente en cincuenta y un segundos. El paso de espera encontró PostgreSQL en estado `healthy`; el paso de estructura mostró la versión 18.7, los avisos de cada objeto verificado y la tabla completa. El job terminó con todos los pasos en verde y las pruebas end-to-end siguieron pasando 7 de 7. La ejecución se puede consultar en https://github.com/kmolano-dot/gestor-incidencias/actions/runs/48194476137.

## 5.6. Límites

Esta comprobación verifica la estructura de la base, no el recorrido completo de la aplicación. Que la tabla exista no demuestra por sí solo que Flask pueda crear, consultar, modificar o eliminar incidencias; eso lo cubren las pruebas end-to-end del punto 5. Tampoco mide rendimiento ni concurrencia.

El script está atado al esquema actual. Si el equipo agrega una columna, cambia un tipo o renombra una restricción, hay que actualizar `scripts/verificar_postgresql.sql` al mismo tiempo. Esa dependencia es intencional: el script funciona como un contrato del esquema y avisa cuando la base y el código dejan de coincidir.

La comprobación se ejecuta sobre una base temporal del runner. En local, el esquema solo se carga cuando el volumen está vacío; para reproducir el despliegue desde cero se usa `docker compose down -v` antes de levantar los contenedores.
