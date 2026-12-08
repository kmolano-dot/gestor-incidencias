# Guion del video — Comprobaciones de PostgreSQL

**Duración objetivo:** 2:30  
**Idea central:** PostgreSQL no solo está encendido: el workflow verifica que el esquema tenga la tabla, las columnas, las restricciones, los índices, la secuencia y el trigger correctos.

## Preparación

1. Abre Docker Desktop y espera a que el motor esté activo.
2. En la raíz del repositorio, levanta el despliegue:

```powershell
docker compose up -d --build
docker compose ps
```

3. Comprueba que la base esté saludable y ejecuta el script en local:

```powershell
Get-Content -Raw scripts\verificar_postgresql.sql | docker compose exec -T db psql -U postgres -d gestor_incidencias -v ON_ERROR_STOP=1
```

4. Deja abiertas estas pestañas:
   - `scripts/verificar_postgresql.sql` en GitHub o en el editor.
   - `.github/workflows/main.yml`, bloque del punto 3.
   - El pull request de esta sección.
   - La ejecución del workflow en GitHub Actions.
   - La salida local del script en la terminal.

No muestres el archivo `.env`, contraseñas ni tokens.

## Guion

| Tiempo | En pantalla | Qué decir |
| --- | --- | --- |
| 0:00–0:15 | Terminal o portada con el repositorio | “Este punto corresponde a las comprobaciones de PostgreSQL. La idea no es solo ver que el contenedor esté encendido, sino comprobar que el esquema se cargó completo después del despliegue.” |
| 0:15–0:45 | `scripts/verificar_postgresql.sql` | “El corazón de esta parte es un script SQL. Verifica que exista la tabla `incidencias`, que tenga las siete columnas esperadas, que los tipos y valores por defecto sean correctos, y que estén la clave primaria, las cuatro restricciones CHECK, los índices, la secuencia y el trigger de actualización de fecha.” |
| 0:45–1:10 | `main.yml`, bloque del punto 3 | “El workflow primero espera a que PostgreSQL esté en estado `healthy`. Después ejecuta el script con `psql`, `ON_ERROR_STOP=1` y la opción `-T` de Docker Compose. Si una comprobación falla, `psql` termina con error y el workflow se detiene antes de seguir con Flask.” |
| 1:10–1:40 | Terminal con la ejecución local | “En local, el script termina con código 0. Muestra la base, la versión 18.6, la tabla, las siete columnas, la clave primaria, las cuatro restricciones, los tres índices, la secuencia y el trigger. Al final imprime la estructura completa con `\d public.incidencias`.” |
| 1:40–2:05 | GitHub Actions: paso de espera y paso de estructura | “En GitHub Actions se ven los dos pasos. Primero la espera de PostgreSQL y después la comprobación del esquema, con los avisos de cada objeto verificado. El workflow completo queda en verde y las pruebas end-to-end de Diego siguen pasando.” |
| 2:05–2:20 | Pull request y checks | “También probé la ruta de fallo: si elimino una restricción, el script detecta el error y devuelve un código distinto de cero. Eso es lo que hace que la comprobación sirva de verdad.” |
| 2:20–2:30 | Cierre | “Con esto queda cubierta la parte de PostgreSQL: la base está disponible, el esquema está completo y el workflow lo verifica antes de probar la aplicación.” |

## Cómo mencionar la autoría

Puedes decir:

> “Este punto correspondía a las comprobaciones de PostgreSQL y lo cerramos en equipo para que la entrega quedara completa.”

Si prefieres ser explícito, di:

> “A Lina le correspondía este punto; como no pudo continuar, asumí el cierre del código, la documentación y las evidencias.”

Cualquiera de las dos formas es válida. Lo importante es que el documento y el video no atribuyan a Lina un trabajo que no realizó.

## Comandos de respaldo

Si PowerShell no acepta la redirección, usa:

```powershell
cmd /c "docker compose exec -T db psql -U postgres -d gestor_incidencias -v ON_ERROR_STOP=1 < scripts\verificar_postgresql.sql"
```

Si el volumen ya tiene datos y quieres reproducir la inicialización desde cero:

```powershell
docker compose down -v
docker compose up -d --build
```

Ojo: `down -v` borra la base de desarrollo.

## Tomas de respaldo

Si GitHub Actions está lento, usa las capturas de `docs/entrega3-github-actions/jorge/`:

- `07-verificar_postgresql.png`
- `08-bloque-workflow-comprobaciones-sql.png`
- `09-resultado-local.png`
- `10-espera-actions.png`
- `11-esquema-actions.png`
- `12-pr-checks.png`
