DO $$
DECLARE
    v_task RECORD;
    v_exitos INT := 0;
    v_fallos INT := 0;
BEGIN
    RAISE NOTICE '================================================================';
    RAISE NOTICE '🛡️ DBA SQUAD: PROTOCOLO DE ENDURECIMIENTO V2 (ZERO TRUST)';
    RAISE NOTICE '================================================================';

    -- Matriz Operativa. Cambia el primer valor a 'false' para desactivar una regla.
    FOR v_task IN (
        -- 1. BLOQUEO DE ESQUEMA PÚBLICO
        SELECT 
            true AS is_active, 
            'REVOKE CREATE, USAGE ON SCHEMA public FROM PUBLIC;' AS sql_cmd, 
            'Bloquear creación y uso del esquema public por defecto' AS description
        UNION ALL
        
        -- 2. BLOQUEO DE CONEXIÓN GLOBAL
        SELECT 
            true, 
            'REVOKE CONNECT, TEMPORARY ON DATABASE current_database() FROM PUBLIC;', 
            'Bloquear conexión y creación de tablas temporales en la BD actual'
        UNION ALL
        
        -- 3. BARRIDO DE FUNCIONES EXISTENTES
        SELECT 
            true, 
            'REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;', 
            'Revocar ejecución de funciones existentes en esquema public'
        UNION ALL
        
        -- 4. BARRIDO DE PROCEDIMIENTOS EXISTENTES
        SELECT 
            true, 
            'REVOKE EXECUTE ON ALL PROCEDURES IN SCHEMA public FROM PUBLIC;', 
            'Revocar ejecución de procedimientos existentes en esquema public'
        UNION ALL
        
        -- 5. DEFENSA EN PROFUNDIDAD (Tablas)
        SELECT 
            true, 
            'REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;', 
            'Revocar cualquier privilegio huérfano sobre tablas en public'
        UNION ALL
        
        -- 6. PREVENCIÓN FUTURA (Nota: Solo aplica a objetos creados por el rol actual)
        SELECT 
            true, 
            'ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;', 
            'Prevenir permisos EXECUTE automáticos (Requiere aplicarse por cada Rol Creador)'
        UNION ALL
        
        -- =====================================================================
        -- ⚠️ ZONA DE ALTO RIESGO: OCULTAMIENTO DE CÓDIGO FUENTE EN PG_CATALOG
        -- =====================================================================
        
        -- 7. Revocar acceso total a pg_proc
        SELECT 
            true, -- Cambiar a false si rompe ORMs o pg_dump
            'REVOKE ALL PRIVILEGES ON TABLE pg_catalog.pg_proc FROM PUBLIC;', 
            'Revocar acceso base a pg_catalog.pg_proc'
        UNION ALL
        
        -- 8. Generación dinámica del GRANT excluyendo 'prosrc'
        SELECT 
            true, -- Cambiar a false si rompe ORMs o pg_dump
            (
                SELECT 'GRANT SELECT (' || string_agg(column_name, ',') || ') ON TABLE pg_catalog.pg_proc TO PUBLIC;'
                FROM information_schema.columns 
                WHERE table_name = 'pg_proc' 
                  AND column_name != 'prosrc' 
                  AND table_schema = 'pg_catalog'
            ), 
            'Conceder SELECT en pg_proc excluyendo la columna prosrc (Código Fuente)'
    )
    LOOP
        IF v_task.is_active THEN
            BEGIN
                EXECUTE v_task.sql_cmd;
                RAISE NOTICE '[✔️ ÉXITO] %', v_task.description;
                v_exitos := v_exitos + 1;
            EXCEPTION 
                WHEN OTHERS THEN
                    RAISE WARNING '[❌ FALLO] % | Error: %', v_task.description, SQLERRM;
                    v_fallos := v_fallos + 1;
            END;
        ELSE
            RAISE NOTICE '[⚠️ OMITIDO] %', v_task.description;
        END IF;
    END LOOP;

    RAISE NOTICE '================================================================';
    RAISE NOTICE '📊 REPORTE DE EJECUCIÓN: % controles aplicados | % errores.', v_exitos, v_fallos;
    RAISE NOTICE '================================================================';
END $$;
