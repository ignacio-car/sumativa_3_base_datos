/* ---------------------------------------------------------------------
   ACTIVIDAD SUMATIVA NUMERO 3
    */


/* ---------------------------------------------------------------------
   
   CASO 1: ESTRATEGIA DE SEGURIDAD
   --------------------------------------------------------------------- */


CREATE USER PRY2205_USER1
  IDENTIFIED BY "Biblioteca_Duoc2026"
  DEFAULT TABLESPACE USERS
  TEMPORARY TABLESPACE TEMP
  QUOTA UNLIMITED ON USERS;

-- Usuario del desarrollador: solo consulta, inserta el informe y crea objetos que no ocupan

CREATE USER PRY2205_USER2
  IDENTIFIED BY "Consulta_Duoc2026"
  DEFAULT TABLESPACE USERS
  TEMPORARY TABLESPACE TEMP
  QUOTA 5M ON USERS;

-- Creación de roles

CREATE ROLE PRY2205_ROL_D;   -- para el dueño de las tablas (PRY2205_USER1)
CREATE ROLE PRY2205_ROL_P;   -- para el usuario que consulta (PRY2205_USER2)

/*   ---------------------------------------------------------------------

     Estrategia de asignación de privilegios
      
     --------------------------------------------------------------------- 
   
   */


GRANT CREATE SESSION        TO PRY2205_ROL_D;  -- conectarse
GRANT CREATE TABLE          TO PRY2205_ROL_D;  -- crear tablas (script del modelo)
GRANT CREATE VIEW           TO PRY2205_ROL_D;  -- crear vistas 
GRANT CREATE SYNONYM        TO PRY2205_ROL_D;  -- sinónimos privados
GRANT CREATE PUBLIC SYNONYM TO PRY2205_ROL_D;  -- sinónimos públicos

-- PRY2205_USER2: privilegios individuales de sistema (solo lo pedido en la Tabla 2)
GRANT CREATE SESSION   TO PRY2205_USER2;
GRANT CREATE SEQUENCE  TO PRY2205_USER2;
GRANT CREATE PROCEDURE TO PRY2205_USER2;
GRANT CREATE ROLE      TO PRY2205_USER2;


-- Asignación de roles a usuarios
GRANT PRY2205_ROL_D TO PRY2205_USER1;
GRANT PRY2205_ROL_P TO PRY2205_USER2;


/* ---------------------------------------------------------------------
   2) USUARIO PRY2205_USER1 
   
   --------------------------------------------------------------------- */



-- Sinónimos PÚBLICOS: tablas que necesita PRY2205_USER2 para el informe del CASO 2
CREATE OR REPLACE PUBLIC SYNONYM SYN_PRESTAMO                 FOR PRY2205_USER1.PRESTAMO;
CREATE OR REPLACE PUBLIC SYNONYM SYN_LIBRO                    FOR PRY2205_USER1.LIBRO;
CREATE OR REPLACE PUBLIC SYNONYM SYN_ALUMNO                   FOR PRY2205_USER1.ALUMNO;
CREATE OR REPLACE PUBLIC SYNONYM SYN_CARRERA                  FOR PRY2205_USER1.CARRERA;
CREATE OR REPLACE PUBLIC SYNONYM SYN_REBAJA_MULTA             FOR PRY2205_USER1.REBAJA_MULTA;
CREATE OR REPLACE PUBLIC SYNONYM SYN_VALOR_MULTA_PRESTAMO     FOR PRY2205_USER1.VALOR_MULTA_PRESTAMO;
CREATE OR REPLACE PUBLIC SYNONYM SYN_DETALLE_PRESTAMO_MENSUAL FOR PRY2205_USER1.DETALLE_PRESTAMO_MENSUAL;

-- Sinónimos PRIVADOS: tablas que solo usa el dueño, no se exponen al resto
CREATE OR REPLACE SYNONYM SYN_EJEMPLAR                 FOR PRY2205_USER1.EJEMPLAR;
CREATE OR REPLACE SYNONYM SYN_EMPLEADO                 FOR PRY2205_USER1.EMPLEADO;
CREATE OR REPLACE SYNONYM SYN_AUTOR                    FOR PRY2205_USER1.AUTOR;
CREATE OR REPLACE SYNONYM SYN_EDITORIAL                FOR PRY2205_USER1.EDITORIAL;
CREATE OR REPLACE SYNONYM SYN_ESCUELA                  FOR PRY2205_USER1.ESCUELA;
CREATE OR REPLACE SYNONYM SYN_RESUMEN_PRESTAMO_MENSUAL FOR PRY2205_USER1.RESUMEN_PRESTAMO_MENSUAL;
CREATE OR REPLACE SYNONYM SYN_ERROR_PROCESO_PRESTAMO   FOR PRY2205_USER1.ERROR_PROCESO_PRESTAMO;

-- Permisos para el rol de PRY2205_USER2 (ROL_P)

GRANT SELECT ON PRY2205_USER1.PRESTAMO             TO PRY2205_ROL_P;
GRANT SELECT ON PRY2205_USER1.LIBRO                TO PRY2205_ROL_P;
GRANT SELECT ON PRY2205_USER1.ALUMNO               TO PRY2205_ROL_P;
GRANT SELECT ON PRY2205_USER1.CARRERA              TO PRY2205_ROL_P;
GRANT SELECT ON PRY2205_USER1.REBAJA_MULTA         TO PRY2205_ROL_P;
GRANT SELECT ON PRY2205_USER1.VALOR_MULTA_PRESTAMO TO PRY2205_ROL_P;

-- El informe se guarda en esta tabla
GRANT INSERT, SELECT ON PRY2205_USER1.DETALLE_PRESTAMO_MENSUAL TO PRY2205_ROL_P;


/* ---------------------------------------------------------------------
   3) USUARIO PRY2205_USER2
   CASO 2: CREACIÓN DEL INFORME DETALLE MENSUAL DE PRÉSTAMOS
   --------------------------------------------------------------------- */


CREATE SEQUENCE SEQ_DET_PRESTAMO_MENSUAL
  START WITH 1
  INCREMENT BY 1
  NOCACHE;

/*   ---------------------------------------------------------------------

        Informe de multas
        
     ---------------------------------------------------------------------  
    */
    
INSERT INTO SYN_DETALLE_PRESTAMO_MENSUAL
  (CORRELATIVO, FECHA_PROCESO, PRESTAMOID, LIBRO, EJEMPLARID,
   ALUMNO, CARRERA, DIAS_ATRASO_DEVOLUCION, VALOR_MULTA)
SELECT SEQ_DET_PRESTAMO_MENSUAL.NEXTVAL,
       q.FECHA_PROCESO,
       q.PRESTAMOID,
       q.LIBRO,
       q.EJEMPLARID,
       q.ALUMNO,
       q.CARRERA,
       q.DIAS_ATRASO_DEVOLUCION,
       q.VALOR_MULTA
FROM (
      SELECT TO_CHAR(SYSDATE, 'MM/YYYY')                         AS FECHA_PROCESO,
             p.prestamoid                                        AS PRESTAMOID,
             l.nombre_libro                                      AS LIBRO,
             p.ejemplarid                               AS EJEMPLARID,
             INITCAP(a.nombre || ' ' || a.apaterno || ' ' || a.amaterno) AS ALUMNO,
             c.descripcion                                       AS CARRERA,
             GREATEST(TRUNC(NVL(p.fecha_entrega, p.fecha_termino))
                      - TRUNC(p.fecha_termino), 0)               AS DIAS_ATRASO_DEVOLUCION,
             -- multa base menos la rebaja del convenio (subconsulta), redondeada
             ROUND( NVL(vm.valor_multa, 0)
                    - NVL(vm.valor_multa, 0)
                      * NVL((SELECT r.porc_rebaja_multa
                               FROM SYN_REBAJA_MULTA r
                              WHERE r.carreraid = c.carreraid), 0) / 100
                  )                                              AS VALOR_MULTA
        FROM SYN_PRESTAMO p
        JOIN SYN_ALUMNO  a ON a.alumnoid  = p.alumnoid
        JOIN SYN_CARRERA c ON c.carreraid = a.carreraid
        JOIN SYN_LIBRO   l ON l.libroid   = p.libroid
        LEFT JOIN SYN_VALOR_MULTA_PRESTAMO vm
               ON GREATEST(TRUNC(NVL(p.fecha_entrega, p.fecha_termino))
                           - TRUNC(p.fecha_termino), 0)
                  BETWEEN vm.cant_dias_ini AND vm.cant_dias_ter
       -- préstamos iniciados en el mes de ejecución, pero del año anterior
       WHERE p.fecha_inicio >= TRUNC(ADD_MONTHS(SYSDATE, -12), 'MM')
         AND p.fecha_inicio <  ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -11)
       ORDER BY p.fecha_inicio, p.prestamoid
     ) q;

COMMIT;

--  Revisión del informe, por orden correlativo
SELECT *
  FROM SYN_DETALLE_PRESTAMO_MENSUAL
 ORDER BY CORRELATIVO;


/* ---------------------------------------------------------------------
   4) 
       CREACIÓN DE LA VISTA RESUMEN MENSUAL DE PRÉSTAMOS
   --------------------------------------------------------------------- */

/* Resumen por carrera, calculado desde DETALLE_PRESTAMO_MENSUAL */


CREATE OR REPLACE VIEW VW_RESUMEN_PRESTAMO_MENSUAL AS
SELECT ROW_NUMBER() OVER (PARTITION BY d.fecha_proceso
                          ORDER BY d.carrera)                           AS CORRELATIVO,
       d.fecha_proceso                                                  AS FECHA_PROCESO,
       d.carrera                                                        AS CARRERA,
       (SELECT COUNT(*)
          FROM SYN_ALUMNO a
         WHERE a.carreraid = c.carreraid)                       AS TOTAL_ALUMNOS_CARRERA,
       COUNT(DISTINCT d.alumno)                                         AS TOTAL_ALUMNOS_SOLIC_LIBRO,
       SUM(CASE WHEN d.dias_atraso_devolucion = 0 THEN 1 ELSE 0 END)    AS TOTAL_DEVOL_EN_PLAZO,
       SUM(CASE WHEN d.dias_atraso_devolucion > 0 THEN 1 ELSE 0 END)    AS TOTAL_DEVOL_FUERA_PLAZO,
       NVL(SUM(d.valor_multa), 0)                                       AS VALOR_TOTAL_MULTA
  FROM SYN_DETALLE_PRESTAMO_MENSUAL d
  JOIN SYN_CARRERA c ON c.descripcion = d.carrera
 GROUP BY d.fecha_proceso, d.carrera, c.carreraid
 ORDER BY d.carrera, d.fecha_proceso
WITH READ ONLY;

-- Consulta de prueba de la vista
SELECT * FROM VW_RESUMEN_PRESTAMO_MENSUAL;


/* ---------------------------------------------------------------------
  
         CREACIÓN DE ÍNDICES
   --------------------------------------------------------------------- */


EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'DETALLE_PRESTAMO_MENSUAL');
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'ALUMNO');
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'CARRERA');


EXPLAIN PLAN FOR
SELECT * FROM VW_RESUMEN_PRESTAMO_MENSUAL;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

CREATE INDEX IDX_ALUMNO_CARRERA
    ON ALUMNO (carreraid);

CREATE INDEX IDX_CARRERA_DESCRIPCION
    ON CARRERA (DESCRIPCION);

CREATE INDEX IDX_DET_PREST_MENSUAL_RESUMEN
    ON DETALLE_PRESTAMO_MENSUAL (CARRERA, FECHA_PROCESO, ALUMNO,
                                 DIAS_ATRASO_DEVOLUCION, VALOR_MULTA);

-- Estadísticas con los índices ya creados
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'DETALLE_PRESTAMO_MENSUAL');
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'ALUMNO');
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'CARRERA');


EXPLAIN PLAN FOR
SELECT * FROM VW_RESUMEN_PRESTAMO_MENSUAL;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

