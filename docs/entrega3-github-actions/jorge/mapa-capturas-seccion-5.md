# Mapa para integrar la sección 5 en el Word

Este archivo no se pega en el informe. Sirve para ubicar las capturas y revisar los detalles de formato.

## Formato en Word

- La línea `# 5. Comprobaciones de PostgreSQL` debe quedar con el estilo **Título 1**.
- Las líneas `## 5.1.` a `## 5.6.` deben quedar con el estilo **Título 2**.
- Los párrafos van con el estilo **Normal**.
- La lista de comprobaciones de 5.2 puede quedar como lista con viñetas.
- En los lugares marcados `[ESPACIO PARA CAPTURA ...]` se inserta la imagen y debajo se deja el pie de figura.

## Capturas de la sección 5

| Figura | Archivo sugerido | Dónde va | Qué debe mostrar |
| --- | --- | --- | --- |
| K | `07-verificar_postgresql.png` | Después de 5.2 | El archivo `scripts/verificar_postgresql.sql` con las comprobaciones principales |
| L | `08-bloque-workflow-comprobaciones-sql.png` | Después de 5.3 | El bloque del punto 3 en `main.yml` |
| M | `09-resultado-local.png` | En 5.4 | La salida local del script o de `\d public.incidencias` |
| N | `10-espera-actions.png` | En 5.5 | El paso “Esperar a que PostgreSQL acepte conexiones” en verde |
| O | `11-esquema-actions.png` | En 5.5 | El paso “Comprobar la estructura del esquema” con los `NOTICE` y el `\d` |
| P | `12-pr-checks.png` | En 5.5 | El workflow completo en verde y los checks del pull request |

Las capturas deben guardarse en:

`docs/entrega3-github-actions/jorge/`

## Sobre la numeración de figuras

La sección 3 usa A–D, la sección 4 usa E–J y la sección 7 usa 1–9. Para no chocar, la sección 5 usa K–P. Si el equipo decide una numeración global distinta, solo hay que renumerar los pies de figura.

## Atribución del punto

El punto se trabajó en la carpeta de Jorge. El reparto original lo asignaba a Lina, pero ella no pudo continuar y Jorge asumió el cierre. Si el equipo quiere dejar constancia en el informe, basta con una nota breve:

> El punto 3 del reparto correspondía a las comprobaciones de PostgreSQL. Ante la ausencia de Lina, Jorge asumió el cierre de esta parte para que la entrega quedara completa. El código, la documentación y las evidencias de esta sección son de Jorge.

El workflow ya tiene el comentario del punto 3 a nombre de Jorge.

## Estrategia de rama y pull request

El PR #24, de la parte de Docker, ya está integrado en `main`. La rama `feature/comprobaciones-postgresql` se actualizó con `main`, así que el PR de esta sección solo contiene el cambio del punto 3 y la documentación de PostgreSQL.

## Evidencias que hay que tomar cuando exista el PR

1. Abrir el PR de la sección 5.
2. Esperar los checks.
3. Entrar a la ejecución del workflow **“Despliegue y pruebas de despliegue”**.
4. Capturar el paso **“Esperar a que PostgreSQL acepte conexiones”**.
5. Capturar el paso **“Comprobar la estructura del esquema”** con los `NOTICE` y la salida de `\d public.incidencias`.
6. Capturar el job completo en verde y los checks del PR.
7. Actualizar la sección 5.5 con el número de ejecución y el enlace.

## Texto sugerido para la sección 8

Después de agregar el PR #24, agregar también el PR de esta sección. El texto puede ser:

> El pull request de las comprobaciones de PostgreSQL agrega el script `scripts/verificar_postgresql.sql` y reemplaza el paso que solo imprimía la estructura por una verificación con `ON_ERROR_STOP=1`. El script comprueba la tabla, las columnas, las restricciones, los índices, la secuencia y el trigger, y detiene el workflow si el esquema no coincide.

## Referencias

El documento ya incluye PostgreSQL en las referencias. Si se quiere citar la comprobación del esquema, se puede agregar:

> The PostgreSQL Global Development Group. (s. f.). *PostgreSQL documentation*. https://www.postgresql.org/docs/

No hace falta agregar una referencia nueva si se mantiene la que ya está en el documento.
