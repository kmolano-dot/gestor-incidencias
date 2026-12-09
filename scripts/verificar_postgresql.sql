-- Comprobaciones del esquema de PostgreSQL para la tercera entrega.
-- Se ejecuta con psql y ON_ERROR_STOP=1: cualquier fallo detiene el workflow.

\echo 'Base de datos y usuario de la comprobacion:'
SELECT current_database() AS base_de_datos, current_user AS usuario;

\echo 'Version del servidor:'
SHOW server_version;

DO $$
DECLARE
    errores text[] := ARRAY[]::text[];
    columnas text[];
    indices text[];
    restriccion text;
    restricciones_esperadas text[] := ARRAY[
        'chk_incidencias_titulo_no_vacio',
        'chk_incidencias_descripcion_no_vacia',
        'chk_incidencias_prioridad',
        'chk_incidencias_estado'
    ];
BEGIN
    -- Version de PostgreSQL: el esquema es un volcado de PostgreSQL 18.
    IF current_setting('server_version_num')::int < 180000 THEN
        errores := array_append(errores, 'PostgreSQL es anterior a la version 18');
    END IF;

    -- Tabla principal.
    IF NOT EXISTS (
        SELECT 1
          FROM pg_class c
          JOIN pg_namespace n ON n.oid = c.relnamespace
         WHERE n.nspname = 'public'
           AND c.relname = 'incidencias'
           AND c.relkind = 'r'
    ) THEN
        errores := array_append(errores, 'no existe la tabla public.incidencias');
    ELSE
        RAISE NOTICE 'Tabla public.incidencias encontrada';
    END IF;

    -- Columnas esperadas, en el orden del esquema.
    SELECT array_agg(column_name ORDER BY ordinal_position)
      INTO columnas
      FROM information_schema.columns
     WHERE table_schema = 'public'
       AND table_name = 'incidencias';

    IF columnas IS DISTINCT FROM ARRAY[
        'id',
        'titulo',
        'descripcion',
        'prioridad',
        'estado',
        'fecha_creacion',
        'fecha_actualizacion'
    ] THEN
        errores := array_append(
            errores,
            format('las columnas no coinciden con el esquema: %s', columnas)
        );
    ELSE
        RAISE NOTICE 'Las siete columnas esperadas existen en el orden correcto';
    END IF;

    -- Tipos, nulabilidad, identidad y valores por defecto de cada columna.
    IF NOT EXISTS (
        SELECT 1
          FROM information_schema.columns
         WHERE table_schema = 'public'
           AND table_name = 'incidencias'
           AND column_name = 'id'
           AND data_type = 'bigint'
           AND is_nullable = 'NO'
           AND is_identity = 'YES'
    ) THEN
        errores := array_append(errores, 'id no es bigint NOT NULL GENERATED ALWAYS AS IDENTITY');
    END IF;

    IF NOT EXISTS (
        SELECT 1
          FROM information_schema.columns
         WHERE table_schema = 'public'
           AND table_name = 'incidencias'
           AND column_name = 'titulo'
           AND data_type = 'character varying'
           AND character_maximum_length = 150
           AND is_nullable = 'NO'
    ) THEN
        errores := array_append(errores, 'titulo no es varchar(150) NOT NULL');
    END IF;

    IF NOT EXISTS (
        SELECT 1
          FROM information_schema.columns
         WHERE table_schema = 'public'
           AND table_name = 'incidencias'
           AND column_name = 'descripcion'
           AND data_type = 'text'
           AND is_nullable = 'NO'
    ) THEN
        errores := array_append(errores, 'descripcion no es text NOT NULL');
    END IF;

    IF NOT EXISTS (
        SELECT 1
          FROM information_schema.columns
         WHERE table_schema = 'public'
           AND table_name = 'incidencias'
           AND column_name = 'prioridad'
           AND data_type = 'character varying'
           AND character_maximum_length = 10
           AND is_nullable = 'NO'
           AND column_default LIKE '''Media''%'
    ) THEN
        errores := array_append(errores, 'prioridad no es varchar(10) NOT NULL DEFAULT ''Media''');
    END IF;

    IF NOT EXISTS (
        SELECT 1
          FROM information_schema.columns
         WHERE table_schema = 'public'
           AND table_name = 'incidencias'
           AND column_name = 'estado'
           AND data_type = 'character varying'
           AND character_maximum_length = 20
           AND is_nullable = 'NO'
           AND column_default LIKE '''Pendiente''%'
    ) THEN
        errores := array_append(errores, 'estado no es varchar(20) NOT NULL DEFAULT ''Pendiente''');
    END IF;

    IF NOT EXISTS (
        SELECT 1
          FROM information_schema.columns
         WHERE table_schema = 'public'
           AND table_name = 'incidencias'
           AND column_name = 'fecha_creacion'
           AND data_type = 'timestamp with time zone'
           AND is_nullable = 'NO'
           AND column_default LIKE 'CURRENT_TIMESTAMP%'
    ) THEN
        errores := array_append(errores, 'fecha_creacion no es timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP');
    END IF;

    IF NOT EXISTS (
        SELECT 1
          FROM information_schema.columns
         WHERE table_schema = 'public'
           AND table_name = 'incidencias'
           AND column_name = 'fecha_actualizacion'
           AND data_type = 'timestamp with time zone'
           AND is_nullable = 'NO'
           AND column_default LIKE 'CURRENT_TIMESTAMP%'
    ) THEN
        errores := array_append(errores, 'fecha_actualizacion no es timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP');
    END IF;

    -- Clave primaria.
    IF NOT EXISTS (
        SELECT 1
          FROM pg_constraint c
          JOIN pg_class t ON t.oid = c.conrelid
          JOIN pg_namespace n ON n.oid = t.relnamespace
         WHERE n.nspname = 'public'
           AND t.relname = 'incidencias'
           AND c.contype = 'p'
           AND c.conname = 'incidencias_pkey'
    ) THEN
        errores := array_append(errores, 'falta la clave primaria incidencias_pkey');
    ELSE
        RAISE NOTICE 'Clave primaria incidencias_pkey encontrada';
    END IF;

    -- Restricciones CHECK del esquema.
    FOREACH restriccion IN ARRAY restricciones_esperadas LOOP
        IF NOT EXISTS (
            SELECT 1
              FROM pg_constraint c
              JOIN pg_class t ON t.oid = c.conrelid
              JOIN pg_namespace n ON n.oid = t.relnamespace
             WHERE n.nspname = 'public'
               AND t.relname = 'incidencias'
               AND c.contype = 'c'
               AND c.conname = restriccion
        ) THEN
            errores := array_append(
                errores,
                format('falta la restriccion %s', restriccion)
            );
        END IF;
    END LOOP;

    IF (
        SELECT count(*)
          FROM pg_constraint c
          JOIN pg_class t ON t.oid = c.conrelid
          JOIN pg_namespace n ON n.oid = t.relnamespace
         WHERE n.nspname = 'public'
           AND t.relname = 'incidencias'
           AND c.contype = 'c'
           AND c.conname LIKE 'chk_incidencias_%'
    ) <> 4 THEN
        errores := array_append(errores, 'no hay exactamente cuatro restricciones CHECK');
    ELSE
        RAISE NOTICE 'Las cuatro restricciones CHECK esperadas existen';
    END IF;

    -- Indices: los dos indices de busqueda y el indice de la clave primaria.
    SELECT array_agg(indexname ORDER BY indexname)
      INTO indices
      FROM pg_indexes
     WHERE schemaname = 'public'
       AND tablename = 'incidencias';

    IF indices IS DISTINCT FROM ARRAY[
        'idx_incidencias_estado',
        'idx_incidencias_prioridad',
        'incidencias_pkey'
    ] THEN
        errores := array_append(
            errores,
            format('los indices no coinciden con el esquema: %s', indices)
        );
    ELSE
        RAISE NOTICE 'Los indices de estado, prioridad y clave primaria existen';
    END IF;

    -- Secuencia del identificador.
    IF pg_get_serial_sequence('public.incidencias', 'id') IS NULL THEN
        errores := array_append(errores, 'id no tiene una secuencia asociada');
    ELSE
        RAISE NOTICE 'Secuencia del identificador encontrada';
    END IF;

    -- Funcion y trigger de actualizacion de fecha.
    IF NOT EXISTS (
        SELECT 1
          FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
         WHERE n.nspname = 'public'
           AND p.proname = 'actualizar_fecha_incidencia'
    ) THEN
        errores := array_append(errores, 'falta la funcion actualizar_fecha_incidencia');
    END IF;

    IF NOT EXISTS (
        SELECT 1
          FROM pg_trigger tg
          JOIN pg_class t ON t.oid = tg.tgrelid
          JOIN pg_namespace n ON n.oid = t.relnamespace
          JOIN pg_proc p ON p.oid = tg.tgfoid
         WHERE n.nspname = 'public'
           AND t.relname = 'incidencias'
           AND tg.tgname = 'trg_actualizar_fecha_incidencia'
           AND tg.tgenabled <> 'D'
           AND p.proname = 'actualizar_fecha_incidencia'
    ) THEN
        errores := array_append(errores, 'falta el trigger trg_actualizar_fecha_incidencia o esta deshabilitado');
    ELSE
        RAISE NOTICE 'Trigger trg_actualizar_fecha_incidencia encontrado y habilitado';
    END IF;

    IF cardinality(errores) > 0 THEN
        RAISE EXCEPTION 'Fallaron las comprobaciones de PostgreSQL: %',
            array_to_string(errores, '; ');
    END IF;

    RAISE NOTICE 'Esquema de PostgreSQL correcto: tabla, columnas, restricciones, indices, secuencia y trigger verificados';
END
$$;

\echo 'Estructura de la tabla public.incidencias:'
\d public.incidencias
