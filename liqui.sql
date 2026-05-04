CREATE DATABASE liqui;
USE liqui;
 
 
-- Tabla empleados 
CREATE TABLE empleados(
	id INT PRIMARY KEY AUTO_INCREMENT,
    nombre VARCHAR(100),
    salario_base DECIMAL(12,2)
);
 
-- Tabla movimientos_nomina 
CREATE TABLE movimientos_nomina(
	id INT PRIMARY KEY AUTO_INCREMENT,
    empleado_id INT,
    -- ENUM -> evita errores de escritura
    tipo ENUM('HORAS', 'BONO', 'DESCUENTO'),
    valor DECIMAL(10,2),
    fecha TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (empleado_id) REFERENCES empleados(id)
);
 
-- Tabla nomina
CREATE TABLE nomina(
	id INT PRIMARY KEY AUTO_INCREMENT,
    empleado_id INT,
    total_devengado DECIMAL(12,2) DEFAULT 0,
    total_descuento DECIMAL(12,2) DEFAULT 0,
    salario_final DECIMAL(12,2) DEFAULT 0,
    FOREIGN KEY (empleado_id) REFERENCES empleados(id)
);
 
-- Tabla auditoria_nomina
CREATE TABLE auditoria_nomina(
	id INT PRIMARY KEY AUTO_INCREMENT,
    empleado_id INT,
    salario_anterior DECIMAL(12,2),
    salario_nuevo DECIMAL(12,2),
    fecha TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    -- FK
    FOREIGN KEY (empleado_id) REFERENCES empleados(id)
);
 
 
-- PROCEDURE PRINCIPAL - liquidar_nomina_empleado
DELIMITER $$
CREATE PROCEDURE liquidar_nomina_empleado
(
	IN p_empleado_id INT,
    INOUT p_salario DECIMAL(12,2),
    OUT p_count INT
)
BEGIN 
	-- Variables del cursor
    DECLARE v_tipo ENUM('HORAS', 'BONO', 'DESCUENTO');
    DECLARE v_valor DECIMAL(10,2);
	DECLARE v_salario_base DECIMAL(12,2);
 
    
    -- Control del cursor
    DECLARE done INT DEFAULT 0;
    -- Acumuladores
    DECLARE total_dev DECIMAL(12,2) DEFAULT 0;
    DECLARE total_desc DECIMAL(12,2) DEFAULT 0;
    -- Contador de movimientos
    DECLARE contador INT DEFAULT 0;
    -- Cursor SOLO del empleado
	DECLARE cur CURSOR FOR 
		SELECT tipo, valor
        FROM movimientos_nomina
        WHERE empleado_id = p_empleado_id;
 
	DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = 1;
    OPEN cur;
    read_loop: LOOP
		FETCH cur INTO v_tipo, v_valor;
		IF done = 1 THEN 
			LEAVE read_loop;
		END IF;
		SET contador = contador + 1;
		-- Clasificacion de movimientos
		IF v_tipo = 'HORAS' THEN
			SET total_dev = total_dev + v_valor;
		ELSEIF v_tipo = 'BONO' THEN 
			SET total_dev = total_dev + v_valor;
		ELSEIF v_tipo = 'DESCUENTO' THEN 
			SET total_desc = total_desc + v_valor;
		END IF;
	END LOOP;
	CLOSE cur;
	-- Obtener salario base
	SELECT salario_base 
	INTO v_salario_base
	FROM empleados
	WHERE id = p_empleado_id;
    -- Calculo final
    SET p_salario = v_salario_base + total_dev - total_desc;
    SET p_count = contador;
END $$
DELIMITER ;
 
-- Procedure VALIDACION
DELIMITER $$
CREATE PROCEDURE validar_descuento(
	IN p_empleado_id INT
)
BEGIN 
	DECLARE total_desc DECIMAL(12,2);
	DECLARE salario_base DECIMAL(12,2);
    -- Sumar descuentos actuales 
    SELECT IFNULL(SUM(valor), 0) 
    INTO total_desc
    FROM movimientos_nomina
    WHERE empleado_id = p_empleado_id
    AND tipo = 'DESCUENTO';
    -- Obtener salario base 
    SELECT salario_base 
    INTO salario_base
    FROM empleados
    WHERE id = p_empelado_id;
    -- Validacion
	IF total_desc > (salario_base * 0.5) THEN
		SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'no cumple para el descuento';
	END IF;
END $$
DELIMITER ;

DELIMITER //
CREATE TRIGGER tgr_validar_descuento
BEFORE INSERT ON movimientos_nomina
FOR EACH ROW

BEGIN
	IF NEW.tipo = 'DECUENTO' THEN
		CALL validar_descuento(new.empleado_id);
	END IF;

END //
DELIMITER ;

DELIMITER //
CREATE TRIGGER tgr_liquidar_nomina
AFTER INSERT ON movimientos_nomina
FOR EACH ROW
BEGIN
	DECLARE salario_temp DECIMAL (12,2) DEFAULT 0;
	DECLARE total_mov INT;
    
    CALL liquidar_nomina_empleados (
    NEW.empleado_id,
    salario_mov
    );


	INSERT INTO nomina(empleado_id, salario_final)
    VALUES(NEW.empleado_id, salario_temp)
    ON DUPLICATE KEY UPDATE salario_final = salario_temp;
END //

DELIMITER ;
	
DELIMITER //
CREATE TRIGGER tgr_auditoria_nomina
AFTER UPDATE ON nomina
FOR EACH ROW
BEGIN
	INSERT INTO auditoria_nomina(
    empleado_id,
    salario_antertior,
    salario_nuevo
    )
	VALUES(
    NEW.empleado_id,
    OLD.salario_final,
    NEW.salario_final
    );

END //
DELIMITER ;

INSERT INTO empleados(nombre, salario_base)
VALUES('pepe',20000000);

INSERT INTO movimientos_nomina(empleado_id, tipo, valor) VALUES
	(1,'HORAS',20000),
	(1,'BONO',300000),
	(1,'DESCUENTO',100000),
	(1,'DESCUENTO',500000),
	(1,'BONO',300000);
    
SELECT * FROM nomina;
SELECT * FROM auditoria_nomina;
