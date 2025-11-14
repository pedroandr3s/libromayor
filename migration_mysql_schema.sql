-- =====================================================
-- MIGRACIÓN DE FIREBASE A MYSQL - LIBRO MAYOR
-- Sistema de Contabilidad - Esquema Completo
-- =====================================================
-- Versión: 1.0
-- Fecha: 2025-01-13
-- Base de datos objetivo: MySQL 8.0+
-- =====================================================

-- Crear base de datos
CREATE DATABASE IF NOT EXISTS railway
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE railway;

-- =====================================================
-- 1. TABLA: empresas
-- Almacena información de las empresas/negocios
-- =====================================================
CREATE TABLE empresas (
  id INT AUTO_INCREMENT PRIMARY KEY,
  firebase_id VARCHAR(100) NULL COMMENT 'ID original de Firebase (para referencia)',
  nombre VARCHAR(255) NOT NULL COMMENT 'Nombre de la empresa',
  rut VARCHAR(20) NOT NULL COMMENT 'RUT chileno con formato (ej: 12.345.678-9)',
  direccion VARCHAR(500) NULL COMMENT 'Dirección de la empresa',
  giro VARCHAR(255) NULL COMMENT 'Giro o actividad comercial',
  comuna VARCHAR(100) NULL COMMENT 'Comuna',
  fecha_creacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  fecha_actualizacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

  -- Índices
  UNIQUE INDEX idx_rut (rut),
  INDEX idx_nombre (nombre),
  INDEX idx_firebase_id (firebase_id)
) ENGINE=InnoDB COMMENT='Empresas registradas en el sistema';

-- =====================================================
-- 2. TABLA: tipos_cuenta
-- Catálogo de tipos de cuenta (base + personalizados)
-- =====================================================
CREATE TABLE tipos_cuenta (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL COMMENT 'Nombre del tipo de cuenta',
  es_base BOOLEAN DEFAULT FALSE COMMENT 'TRUE si es un tipo predefinido del sistema',
  empresa_id INT NULL COMMENT 'ID de empresa (NULL si es tipo base)',
  activo BOOLEAN DEFAULT TRUE COMMENT 'Indica si el tipo está activo',
  fecha_creacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

  -- Relaciones
  FOREIGN KEY (empresa_id) REFERENCES empresas(id) ON DELETE CASCADE,

  -- Índices
  UNIQUE INDEX idx_tipo_empresa (nombre, empresa_id),
  INDEX idx_nombre (nombre),
  INDEX idx_es_base (es_base)
) ENGINE=InnoDB COMMENT='Tipos de cuenta base y personalizados por empresa';

-- =====================================================
-- 3. TABLA: registros
-- Registro principal de transacciones contables
-- =====================================================
CREATE TABLE registros (
  id INT AUTO_INCREMENT PRIMARY KEY,
  firebase_id VARCHAR(100) NULL COMMENT 'ID original de Firebase',
  empresa_id INT NOT NULL COMMENT 'ID de la empresa',
  mes VARCHAR(20) NOT NULL COMMENT 'Mes del registro (ej: Enero, Febrero)',
  año YEAR NOT NULL COMMENT 'Año del registro',
  control DECIMAL(15,2) DEFAULT 0 COMMENT 'Total de control (auto-calculado)',
  total DECIMAL(15,2) DEFAULT 0 COMMENT 'Total neto (debe - haber)',
  fecha_registro DATETIME NOT NULL COMMENT 'Fecha y hora del registro',
  fecha_creacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  fecha_actualizacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

  -- Relaciones
  FOREIGN KEY (empresa_id) REFERENCES empresas(id) ON DELETE CASCADE,

  -- Índices compuestos para búsquedas frecuentes
  INDEX idx_empresa_mes_año (empresa_id, mes, año),
  INDEX idx_fecha_registro (fecha_registro),
  INDEX idx_firebase_id (firebase_id)
) ENGINE=InnoDB COMMENT='Registros contables principales';

-- =====================================================
-- 4. TABLA: registros_detalle
-- Detalles de cada registro (múltiples líneas por registro)
-- Reemplaza el array 'datos' de Firebase
-- =====================================================
CREATE TABLE registros_detalle (
  id INT AUTO_INCREMENT PRIMARY KEY,
  registro_id INT NOT NULL COMMENT 'ID del registro padre',
  detalle VARCHAR(500) NOT NULL COMMENT 'Descripción de la transacción',
  tipo_cuenta_id INT NOT NULL COMMENT 'ID del tipo de cuenta',
  tipo_transaccion ENUM('debe', 'haber') NOT NULL COMMENT 'Tipo: debe o haber',
  monto DECIMAL(15,2) NOT NULL COMMENT 'Monto de la transacción',
  orden TINYINT UNSIGNED DEFAULT 0 COMMENT 'Orden dentro del registro',

  -- Relaciones
  FOREIGN KEY (registro_id) REFERENCES registros(id) ON DELETE CASCADE,
  FOREIGN KEY (tipo_cuenta_id) REFERENCES tipos_cuenta(id) ON DELETE RESTRICT,

  -- Índices
  INDEX idx_registro (registro_id),
  INDEX idx_tipo_cuenta (tipo_cuenta_id),
  INDEX idx_tipo_transaccion (tipo_transaccion)
) ENGINE=InnoDB COMMENT='Detalles de los registros contables';

-- =====================================================
-- 5. TABLA: movimientos_debe
-- Movimientos de débito (desnormalizado para performance)
-- Equivalente a la colección 'debe' de Firebase
-- =====================================================
CREATE TABLE movimientos_debe (
  id INT AUTO_INCREMENT PRIMARY KEY,
  firebase_id VARCHAR(100) NULL COMMENT 'ID original de Firebase',
  empresa_id INT NOT NULL,
  mes VARCHAR(20) NOT NULL,
  año YEAR NOT NULL,
  detalle VARCHAR(500) NOT NULL,
  control DECIMAL(15,2) DEFAULT 0,
  tipo_cuenta_id INT NOT NULL,
  monto DECIMAL(15,2) NOT NULL,
  fecha_movimiento DATETIME NOT NULL,

  -- Relaciones
  FOREIGN KEY (empresa_id) REFERENCES empresas(id) ON DELETE CASCADE,
  FOREIGN KEY (tipo_cuenta_id) REFERENCES tipos_cuenta(id) ON DELETE RESTRICT,

  -- Índices para búsquedas rápidas
  INDEX idx_empresa_mes_año (empresa_id, mes, año),
  INDEX idx_tipo_cuenta (tipo_cuenta_id),
  INDEX idx_fecha (fecha_movimiento),
  INDEX idx_firebase_id (firebase_id)
) ENGINE=InnoDB COMMENT='Movimientos de débito (tabla desnormalizada)';

-- =====================================================
-- 6. TABLA: movimientos_haber
-- Movimientos de crédito (desnormalizado para performance)
-- Equivalente a la colección 'haber' de Firebase
-- =====================================================
CREATE TABLE movimientos_haber (
  id INT AUTO_INCREMENT PRIMARY KEY,
  firebase_id VARCHAR(100) NULL COMMENT 'ID original de Firebase',
  empresa_id INT NOT NULL,
  mes VARCHAR(20) NOT NULL,
  año YEAR NOT NULL,
  detalle VARCHAR(500) NOT NULL,
  control DECIMAL(15,2) DEFAULT 0,
  tipo_cuenta_id INT NOT NULL,
  monto DECIMAL(15,2) NOT NULL,
  fecha_movimiento DATETIME NOT NULL,

  -- Relaciones
  FOREIGN KEY (empresa_id) REFERENCES empresas(id) ON DELETE CASCADE,
  FOREIGN KEY (tipo_cuenta_id) REFERENCES tipos_cuenta(id) ON DELETE RESTRICT,

  -- Índices para búsquedas rápidas
  INDEX idx_empresa_mes_año (empresa_id, mes, año),
  INDEX idx_tipo_cuenta (tipo_cuenta_id),
  INDEX idx_fecha (fecha_movimiento),
  INDEX idx_firebase_id (firebase_id)
) ENGINE=InnoDB COMMENT='Movimientos de crédito (tabla desnormalizada)';

-- =====================================================
-- 7. TABLA: totales_anuales
-- Totales agregados por empresa, año y tipo de cuenta
-- Equivalente a la colección 'totales' de Firebase
-- =====================================================
CREATE TABLE totales_anuales (
  id INT AUTO_INCREMENT PRIMARY KEY,
  empresa_id INT NOT NULL,
  año YEAR NOT NULL,
  tipo_cuenta_id INT NOT NULL,
  total_debito DECIMAL(15,2) DEFAULT 0,
  total_credito DECIMAL(15,2) DEFAULT 0,
  fecha_actualizacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

  -- Relaciones
  FOREIGN KEY (empresa_id) REFERENCES empresas(id) ON DELETE CASCADE,
  FOREIGN KEY (tipo_cuenta_id) REFERENCES tipos_cuenta(id) ON DELETE CASCADE,

  -- Índices
  UNIQUE INDEX idx_empresa_año_tipo (empresa_id, año, tipo_cuenta_id),
  INDEX idx_empresa_año (empresa_id, año)
) ENGINE=InnoDB COMMENT='Totales anuales por tipo de cuenta';

-- =====================================================
-- 8. TABLA: categorias_balance
-- Categorías de balance para tipos de cuenta
-- =====================================================
CREATE TABLE categorias_balance (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(50) NOT NULL COMMENT 'activo, pasivo, perdidas, ganancias',
  descripcion VARCHAR(255) NULL,

  UNIQUE INDEX idx_nombre (nombre)
) ENGINE=InnoDB COMMENT='Catálogo de categorías de balance';

-- Insertar categorías predefinidas
INSERT INTO categorias_balance (nombre, descripcion) VALUES
  ('activo', 'Activos de la empresa'),
  ('pasivo', 'Pasivos de la empresa'),
  ('perdidas', 'Pérdidas del ejercicio'),
  ('ganancias', 'Ganancias del ejercicio');

-- =====================================================
-- 9. TABLA: configuracion_balance
-- Configuración de balance guardada por empresa/año
-- Equivalente a la colección 'balances' de Firebase
-- =====================================================
CREATE TABLE configuracion_balance (
  id INT AUTO_INCREMENT PRIMARY KEY,
  empresa_id INT NOT NULL,
  año YEAR NOT NULL,
  tipo_cuenta_id INT NOT NULL,
  categoria_balance_id INT NOT NULL,
  ultima_actualizacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

  -- Relaciones
  FOREIGN KEY (empresa_id) REFERENCES empresas(id) ON DELETE CASCADE,
  FOREIGN KEY (tipo_cuenta_id) REFERENCES tipos_cuenta(id) ON DELETE CASCADE,
  FOREIGN KEY (categoria_balance_id) REFERENCES categorias_balance(id) ON DELETE CASCADE,

  -- Índices
  UNIQUE INDEX idx_empresa_año_tipo (empresa_id, año, tipo_cuenta_id),
  INDEX idx_empresa_año (empresa_id, año)
) ENGINE=InnoDB COMMENT='Configuraciones de balance guardadas';

-- =====================================================
-- 10. TABLA: transactions (Legacy - opcional)
-- Tabla legacy del prototipo inicial
-- Puede eliminarse si no se usa
-- =====================================================
CREATE TABLE transactions_legacy (
  id INT AUTO_INCREMENT PRIMARY KEY,
  firebase_id VARCHAR(100) NULL,
  fecha DATE NOT NULL,
  total DECIMAL(15,2) DEFAULT 0,
  fecha_creacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

  INDEX idx_fecha (fecha),
  INDEX idx_firebase_id (firebase_id)
) ENGINE=InnoDB COMMENT='Tabla legacy del prototipo (opcional)';

-- =====================================================
-- 11. TABLA: transactions_products (Legacy - opcional)
-- Productos de las transacciones legacy
-- =====================================================
CREATE TABLE transactions_products_legacy (
  id INT AUTO_INCREMENT PRIMARY KEY,
  transaction_id INT NOT NULL,
  nombre VARCHAR(255) NOT NULL,
  precio DECIMAL(15,2) NOT NULL,

  FOREIGN KEY (transaction_id) REFERENCES transactions_legacy(id) ON DELETE CASCADE,
  INDEX idx_transaction (transaction_id)
) ENGINE=InnoDB COMMENT='Productos de transacciones legacy (opcional)';

-- =====================================================
-- 12. TABLA: auditoria
-- Log de cambios para auditoría
-- =====================================================
CREATE TABLE auditoria (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  tabla VARCHAR(50) NOT NULL,
  operacion ENUM('INSERT', 'UPDATE', 'DELETE') NOT NULL,
  registro_id INT NULL,
  datos_anteriores JSON NULL,
  datos_nuevos JSON NULL,
  usuario VARCHAR(100) NULL COMMENT 'Usuario que realizó la operación',
  ip_address VARCHAR(45) NULL,
  fecha TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

  INDEX idx_tabla (tabla),
  INDEX idx_fecha (fecha),
  INDEX idx_operacion (operacion)
) ENGINE=InnoDB COMMENT='Registro de auditoría de cambios';

-- =====================================================
-- TRIGGERS PARA AUDITORÍA
-- =====================================================

-- Trigger para registros - INSERT
DELIMITER //
CREATE TRIGGER trg_registros_insert AFTER INSERT ON registros
FOR EACH ROW
BEGIN
  INSERT INTO auditoria (tabla, operacion, registro_id, datos_nuevos)
  VALUES ('registros', 'INSERT', NEW.id, JSON_OBJECT(
    'empresa_id', NEW.empresa_id,
    'mes', NEW.mes,
    'año', NEW.año,
    'control', NEW.control,
    'total', NEW.total
  ));
END//

-- Trigger para registros - UPDATE
CREATE TRIGGER trg_registros_update AFTER UPDATE ON registros
FOR EACH ROW
BEGIN
  INSERT INTO auditoria (tabla, operacion, registro_id, datos_anteriores, datos_nuevos)
  VALUES ('registros', 'UPDATE', NEW.id,
    JSON_OBJECT(
      'empresa_id', OLD.empresa_id,
      'mes', OLD.mes,
      'año', OLD.año,
      'control', OLD.control,
      'total', OLD.total
    ),
    JSON_OBJECT(
      'empresa_id', NEW.empresa_id,
      'mes', NEW.mes,
      'año', NEW.año,
      'control', NEW.control,
      'total', NEW.total
    )
  );
END//

-- Trigger para registros - DELETE
CREATE TRIGGER trg_registros_delete AFTER DELETE ON registros
FOR EACH ROW
BEGIN
  INSERT INTO auditoria (tabla, operacion, registro_id, datos_anteriores)
  VALUES ('registros', 'DELETE', OLD.id, JSON_OBJECT(
    'empresa_id', OLD.empresa_id,
    'mes', OLD.mes,
    'año', OLD.año,
    'control', OLD.control,
    'total', OLD.total
  ));
END//

DELIMITER ;

-- =====================================================
-- VISTAS ÚTILES
-- =====================================================

-- Vista: Resumen de registros por empresa y mes
CREATE OR REPLACE VIEW v_resumen_registros AS
SELECT
  e.id AS empresa_id,
  e.nombre AS empresa,
  e.rut,
  r.mes,
  r.año,
  COUNT(r.id) AS total_registros,
  SUM(r.control) AS total_control,
  SUM(r.total) AS total_neto,
  MAX(r.fecha_registro) AS ultima_transaccion
FROM empresas e
LEFT JOIN registros r ON e.id = r.empresa_id
GROUP BY e.id, e.nombre, e.rut, r.mes, r.año;

-- Vista: Balance completo con categorías
CREATE OR REPLACE VIEW v_balance_completo AS
SELECT
  e.nombre AS empresa,
  ta.año,
  tc.nombre AS tipo_cuenta,
  ta.total_debito,
  ta.total_credito,
  (ta.total_debito - ta.total_credito) AS saldo,
  CASE
    WHEN ta.total_debito > ta.total_credito THEN ta.total_debito - ta.total_credito
    ELSE 0
  END AS saldo_deudor,
  CASE
    WHEN ta.total_credito > ta.total_debito THEN ta.total_credito - ta.total_debito
    ELSE 0
  END AS saldo_acreedor,
  cb.nombre AS categoria_balance
FROM totales_anuales ta
JOIN empresas e ON ta.empresa_id = e.id
JOIN tipos_cuenta tc ON ta.tipo_cuenta_id = tc.id
LEFT JOIN configuracion_balance cfb ON
  cfb.empresa_id = ta.empresa_id AND
  cfb.año = ta.año AND
  cfb.tipo_cuenta_id = ta.tipo_cuenta_id
LEFT JOIN categorias_balance cb ON cfb.categoria_balance_id = cb.id
ORDER BY e.nombre, ta.año, tc.nombre;

-- Vista: Movimientos consolidados (debe + haber)
CREATE OR REPLACE VIEW v_movimientos_consolidados AS
SELECT
  'debe' AS tipo_movimiento,
  e.nombre AS empresa,
  md.mes,
  md.año,
  md.detalle,
  tc.nombre AS tipo_cuenta,
  md.monto,
  md.fecha_movimiento
FROM movimientos_debe md
JOIN empresas e ON md.empresa_id = e.id
JOIN tipos_cuenta tc ON md.tipo_cuenta_id = tc.id

UNION ALL

SELECT
  'haber' AS tipo_movimiento,
  e.nombre AS empresa,
  mh.mes,
  mh.año,
  mh.detalle,
  tc.nombre AS tipo_cuenta,
  mh.monto,
  mh.fecha_movimiento
FROM movimientos_haber mh
JOIN empresas e ON mh.empresa_id = e.id
JOIN tipos_cuenta tc ON mh.tipo_cuenta_id = tc.id
ORDER BY fecha_movimiento DESC;

-- =====================================================
-- STORED PROCEDURES
-- =====================================================

-- Procedimiento: Calcular totales anuales
DELIMITER //
CREATE PROCEDURE sp_calcular_totales_anuales(
  IN p_empresa_id INT,
  IN p_año YEAR
)
BEGIN
  -- Limpiar totales existentes para recalcular
  DELETE FROM totales_anuales
  WHERE empresa_id = p_empresa_id AND año = p_año;

  -- Calcular totales desde movimientos_debe
  INSERT INTO totales_anuales (empresa_id, año, tipo_cuenta_id, total_debito, total_credito)
  SELECT
    p_empresa_id,
    p_año,
    tipo_cuenta_id,
    SUM(monto) AS total_debito,
    0 AS total_credito
  FROM movimientos_debe
  WHERE empresa_id = p_empresa_id AND año = p_año
  GROUP BY tipo_cuenta_id
  ON DUPLICATE KEY UPDATE
    total_debito = VALUES(total_debito);

  -- Actualizar totales desde movimientos_haber
  INSERT INTO totales_anuales (empresa_id, año, tipo_cuenta_id, total_debito, total_credito)
  SELECT
    p_empresa_id,
    p_año,
    tipo_cuenta_id,
    0 AS total_debito,
    SUM(monto) AS total_credito
  FROM movimientos_haber
  WHERE empresa_id = p_empresa_id AND año = p_año
  GROUP BY tipo_cuenta_id
  ON DUPLICATE KEY UPDATE
    total_credito = VALUES(total_credito);

  SELECT 'Totales anuales calculados exitosamente' AS mensaje;
END//

-- Procedimiento: Validar balance
DELIMITER //
CREATE PROCEDURE sp_validar_balance(
  IN p_registro_id INT
)
BEGIN
  DECLARE v_total_debe DECIMAL(15,2);
  DECLARE v_total_haber DECIMAL(15,2);
  DECLARE v_diferencia DECIMAL(15,2);

  -- Calcular totales
  SELECT
    COALESCE(SUM(CASE WHEN tipo_transaccion = 'debe' THEN monto ELSE 0 END), 0),
    COALESCE(SUM(CASE WHEN tipo_transaccion = 'haber' THEN monto ELSE 0 END), 0)
  INTO v_total_debe, v_total_haber
  FROM registros_detalle
  WHERE registro_id = p_registro_id;

  SET v_diferencia = v_total_debe - v_total_haber;

  -- Retornar resultados
  SELECT
    v_total_debe AS total_debe,
    v_total_haber AS total_haber,
    v_diferencia AS diferencia,
    CASE
      WHEN ABS(v_diferencia) < 0.01 THEN 'BALANCEADO'
      ELSE 'DESBALANCEADO'
    END AS estado;
END//

DELIMITER ;

-- =====================================================
-- FUNCIONES ÚTILES
-- =====================================================

-- Función: Obtener saldo de cuenta
DELIMITER //
CREATE FUNCTION fn_obtener_saldo_cuenta(
  p_empresa_id INT,
  p_año YEAR,
  p_tipo_cuenta_id INT
) RETURNS DECIMAL(15,2)
DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_saldo DECIMAL(15,2);

  SELECT
    COALESCE(total_debito, 0) - COALESCE(total_credito, 0)
  INTO v_saldo
  FROM totales_anuales
  WHERE empresa_id = p_empresa_id
    AND año = p_año
    AND tipo_cuenta_id = p_tipo_cuenta_id;

  RETURN COALESCE(v_saldo, 0);
END//

DELIMITER ;

-- =====================================================
-- DATOS INICIALES - TIPOS DE CUENTA BASE
-- =====================================================
INSERT INTO tipos_cuenta (nombre, es_base, empresa_id) VALUES
  ('Caja', TRUE, NULL),
  ('Ingreso', TRUE, NULL),
  ('Costo', TRUE, NULL),
  ('IVA', TRUE, NULL),
  ('PPM', TRUE, NULL),
  ('Ajuste CF', TRUE, NULL),
  ('Retencion SC', TRUE, NULL),
  ('Honorarios', TRUE, NULL),
  ('Gastos Generales', TRUE, NULL),
  ('CAPITAL', TRUE, NULL),
  ('PERDIDA Y GANANCIA', TRUE, NULL),
  ('CORRECCION MONETARIA', TRUE, NULL),
  ('AJUSTE PPM', TRUE, NULL),
  ('REA REM PPM', TRUE, NULL),
  ('REM PPM', TRUE, NULL),
  ('REV CAPITAL PROPIO', TRUE, NULL),
  ('PROVEDORES', TRUE, NULL),
  ('REAJUSTE REMANENTE PPM', TRUE, NULL),
  ('REMANENTE PPM', TRUE, NULL);

-- =====================================================
-- ÍNDICES ADICIONALES PARA OPTIMIZACIÓN
-- =====================================================

-- Índice para búsquedas de detalle en registros
ALTER TABLE registros_detalle
  ADD INDEX idx_detalle (detalle(100));

-- Índice compuesto para totales anuales
ALTER TABLE totales_anuales
  ADD INDEX idx_año_empresa (año, empresa_id);

-- =====================================================
-- CONFIGURACIÓN DE LA BASE DE DATOS
-- =====================================================

-- Habilitar modo estricto
SET sql_mode = 'STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- Configurar zona horaria (ajustar según necesidad)
SET time_zone = '-03:00'; -- Chile Continental

-- =====================================================
-- INFORMACIÓN DE FINALIZACIÓN
-- =====================================================
SELECT
  'SCHEMA CREADO EXITOSAMENTE' AS status,
  DATABASE() AS base_datos,
  NOW() AS fecha_hora,
  VERSION() AS version_mysql;

-- =====================================================
-- FIN DEL SCHEMA
-- =====================================================
-- ===============================================
-- AGREGAR SISTEMA MULTI-USUARIO (CONTADORES)
-- ===============================================

-- 1. Crear tabla usuarios
CREATE TABLE IF NOT EXISTS usuarios (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(150) NOT NULL,
  email VARCHAR(150) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  fecha_creacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- 2. Añadir usuario_id a empresas
ALTER TABLE empresas
ADD COLUMN usuario_id INT NOT NULL AFTER id;

ALTER TABLE empresas
ADD CONSTRAINT fk_empresas_usuario
FOREIGN KEY (usuario_id) REFERENCES usuarios(id)
ON DELETE CASCADE;
