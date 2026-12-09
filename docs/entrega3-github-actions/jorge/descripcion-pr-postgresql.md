# Descripción para el pull request de PostgreSQL

## Título sugerido

`feat: comprobar la estructura de PostgreSQL en el workflow`

## Cuerpo sugerido

```markdown
## Descripción

Cierra el punto 3 de la tercera entrega: comprobar que PostgreSQL esté disponible y que el esquema se haya cargado completo dentro del despliegue.

El bloque base del PR #22 solo imprimía `\d public.incidencias` y contaba restricciones, así que podía terminar en verde aunque faltara un objeto del esquema. Este cambio reemplaza ese paso por un script SQL con verificaciones reales y `ON_ERROR_STOP=1`.

- Agrega `scripts/verificar_postgresql.sql`, que comprueba la tabla, las siete columnas, los tipos, los valores por defecto, la clave primaria, las cuatro restricciones CHECK, los índices, la secuencia, la función y el trigger.
- Reemplaza el paso del workflow por la ejecución del script después de esperar a que PostgreSQL esté `healthy`.
- Agrega la documentación y las instrucciones de evidencia en `docs/entrega3-github-actions/jorge/`.

El punto 3 correspondía a Lina Bedoya Peña. Ante su ausencia, Jorge Silva Álvarez asumió el cierre del código, la documentación y las evidencias para que la entrega quedara completa.

## Tipo de cambio

- [x] Funcionalidad
- [x] Pruebas
- [x] Documentación
- [ ] Corrección
- [ ] Otro (describir):

## Cómo comprobarlo

Con Docker Desktop abierto, desde la raíz del repositorio:

```powershell
docker compose up -d --build
Get-Content -Raw scripts\verificar_postgresql.sql | docker compose exec -T db psql -U postgres -d gestor_incidencias -v ON_ERROR_STOP=1
```

Resultado esperado: código de salida 0 y los avisos de tabla, columnas, clave primaria, restricciones, índices, secuencia y trigger.

También se comprobó la ruta de fallo en una base temporal: al eliminar `chk_incidencias_estado`, el script terminó con código 3 y reportó la restricción faltante. Eso confirma que el workflow se detiene cuando el esquema está incompleto.

## Evidencias o información adicional

- Documentación: `docs/entrega3-github-actions/jorge/comprobaciones-postgresql.md`.
- Sección para el informe: `docs/entrega3-github-actions/jorge/seccion-5-para-word.md`.
- Capturas en `docs/entrega3-github-actions/jorge/`: `07-verificar_postgresql.png`, `08-bloque-workflow-comprobaciones-sql.png`, `09-resultado-local.png`, `10-espera-actions.png`, `11-esquema-actions.png` y `12-pr-checks.png`.
- Ejecución en GitHub Actions: https://github.com/kmolano-dot/gestor-incidencias/actions/runs/48194476137 (correcta, 51 segundos, pruebas end-to-end 7 de 7).

## Antes de solicitar la revisión

- [x] Trabajé en una rama para este cambio y el pull request apunta a `main`.
- [x] Revisé los archivos incluidos y no agregué credenciales ni archivos locales innecesarios.
- [x] Actualicé la documentación pertinente.
```

## Nota sobre la rama

El PR #24, de la parte de Docker, ya está integrado en `main`. La rama `feature/comprobaciones-postgresql` se actualizó con `main`, así que este PR solo contiene el cambio del punto 3 y la documentación de PostgreSQL.
