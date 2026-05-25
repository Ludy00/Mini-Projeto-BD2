CREATE DATABASE LOCADORA
\C LOCADORA
-- tabelas principais 
-- Categorias
CREATE TABLE categorias (
    id SERIAL PRIMARY KEY,
    nome VARCHAR(50) NOT NULL,
    valor_diaria DECIMAL(10, 2) NOT NULL CHECK (valor_diaria > 0)
);

-- Veículos
CREATE TABLE veiculos (
    id SERIAL PRIMARY KEY,
    modelo VARCHAR(100) NOT NULL,
    placa VARCHAR(10) UNIQUE NOT NULL,
    id_categoria INT REFERENCES categorias(id),
    status VARCHAR(20) DEFAULT 'Disponível' CHECK (status IN ('Disponível', 'Locado', 'Manutenção'))
);

-- Clientes
CREATE TABLE clientes (
    id SERIAL PRIMARY KEY,
    nome VARCHAR(100) NOT NULL,
    cpf VARCHAR(14) UNIQUE NOT NULL
);

-- Locações
CREATE TABLE locacoes (
    id SERIAL PRIMARY KEY,
    id_veiculo INT REFERENCES veiculos(id),
    id_cliente INT REFERENCES clientes(id),
    data_saida TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    data_devolucao TIMESTAMP,
    valor_final DECIMAL(10, 2)
);

--inserção de dados
-- 10 Categorias
INSERT INTO categorias (nome, valor_diaria) VALUES 
('Econômico', 80.00), ('Intermediário', 120.00), ('SUV', 200.00), 
('Luxo', 450.00), ('Picape', 250.00), ('Minivan', 180.00), 
('Esportivo', 500.00), ('Conversível', 600.00), ('Blindado', 800.00), ('Utilitário', 150.00);

-- 10 Veículos
INSERT INTO veiculos (modelo, placa, id_categoria, status) VALUES 
('Fiat Mobi', 'ABC-1234', 1, 'Disponível'), ('VW Gol', 'DEF-5678', 1, 'Locado'),
('Toyota Corolla', 'GHI-9012', 2, 'Disponível'), ('Jeep Renegade', 'JKL-3456', 3, 'Manutenção'),
('BMW 320i', 'MNO-7890', 4, 'Disponível'), ('Ford Ranger', 'PQR-1234', 5, 'Locado'),
('Chevrolet Spin', 'STU-5678', 6, 'Disponível'), ('Porsche 911', 'VWX-9012', 7, 'Disponível'),
('Ferrari 488', 'YZA-3456', 8, 'Disponível'), ('Volvo XC90', 'BCD-7890', 9, 'Locado');

-- 10 Clientes
INSERT INTO clientes (nome, cpf) VALUES 
('Ana Souza', '111.111.111-11'), ('Bruno Lima', '222.222.222-22'),
('Carla Dias', '333.333.333-33'), ('Diego Silva', '444.444.444-44'),
('Elena Rosa', '555.555.555-55'), ('Fabio Reis', '666.666.666-66'),
('Gisele Meira', '777.777.777-77'), ('Hugo Novaes', '888.888.888-88'),
('Igor Viana', '999.999.999-99'), ('Julia Costa', '000.000.000-00');

-- 10 Locações base
INSERT INTO locacoes (id_veiculo, id_cliente, data_saida, valor_final) VALUES 
(2, 1, '2026-05-01 10:00:00', 240.00), (6, 2, '2026-05-02 09:00:00', 500.00),
(10, 3, '2026-05-03 14:30:00', 1600.00), (1, 4, '2026-05-04 08:00:00', 160.00),
(3, 5, '2026-05-05 11:15:00', 360.00), (5, 6, '2026-05-06 16:00:00', 900.00),
(7, 7, '2026-05-07 10:45:00', 360.00), (8, 8, '2026-05-08 07:30:00', 1200.00),
(9, 9, '2026-05-09 13:20:00', 1800.00);

INSERT INTO locacoes (id_veiculo, id_cliente, data_saida, valor_final)
VALUES (4, 10, '2026-05-10 15:50:00', 400.00);


--SELECTS
-- Listar todos os veículos com seus respectivos nomes de categoria:
SELECT v.modelo, v.placa, c.nome AS categoria, c.valor_diaria
FROM veiculos v
JOIN categorias c ON v.id_categoria = c.id;

-- Ver histórico de locações com nomes de clientes e modelos de carros:
SELECT l.data_saida, cl.nome AS cliente, v.modelo AS carro, l.valor_final
FROM locacoes l
JOIN clientes cl ON l.id_cliente = cl.id
JOIN veiculos v ON l.id_veiculo = v.id;


-- =======================================================================
-- Parte 2
-- =======================================================================

-- Estrutura de suporte para Auditoria, para TRIGGERS
CREATE TABLE log_auditoria_veiculos (
    id SERIAL PRIMARY KEY,
    id_veiculo INT,
    placa VARCHAR(10),
    status_antigo VARCHAR(20),
    status_novo VARCHAR(20),
    usuario_alterou VARCHAR(50) DEFAULT CURRENT_USER,
    data_alteracao TIMESTAMP DEFAULT NOW()
);

--Funcões
-- Function 1: Calcula estimativa de preço por dias informados e retorna o valor
CREATE OR REPLACE FUNCTION fn_calcular_total_estimado(p_id_veiculo INT, p_dias INT)
RETURNS DECIMAL(10,2) AS $$
DECLARE
    v_valor_diaria DECIMAL(10,2);
BEGIN
    SELECT cat.valor_diaria INTO v_valor_diaria
    FROM veiculos v
    JOIN categorias cat ON v.id_categoria = cat.id
    WHERE v.id = p_id_veiculo;

    RETURN v_valor_diaria * p_dias;
END;
$$ LANGUAGE plpgsql;

-- Function 2: Agrupa veículos por faixas tarifárias comerciais
CREATE OR REPLACE FUNCTION fn_classificar_faixa_preco(p_id_veiculo INT)
RETURNS VARCHAR AS $$
DECLARE
    v_diaria DECIMAL(10,2);
    v_faixa VARCHAR(30);
BEGIN
    SELECT cat.valor_diaria INTO v_diaria
    FROM veiculos v
    JOIN categorias cat ON v.id_categoria = cat.id
    WHERE v.id = p_id_veiculo;

    CASE 
        WHEN v_diaria < 150.00 THEN v_faixa := 'Econômica/Acessível';
        WHEN v_diaria BETWEEN 150.00 AND 300.00 THEN v_faixa := 'Intermediária Padrão';
        ELSE v_faixa := 'Premium/Alto Padrão';
    END CASE;

    RETURN v_faixa;
END;
$$ LANGUAGE plpgsql;

-- Function 3: Atualização em lote das tarifas da locadora
CREATE OR REPLACE PROCEDURE pr_reajustar_tarifas_loop(p_percentual DECIMAL)
AS $$
DECLARE
    v_linha RECORD;
BEGIN
    FOR v_linha IN SELECT id, valor_diaria FROM categorias LOOP
        UPDATE categorias 
        SET valor_diaria = valor_diaria * (1 + (p_percentual / 100))
        WHERE id = v_linha.id;
    END LOOP;
END;
$$ LANGUAGE plpgsql;

--VIEWS
-- View 1: Relatório gerencial cruzando dados transacionais
CREATE OR REPLACE VIEW vw_relatorio_geral_locacoes AS
SELECT 
    l.id AS codigo_locacao,
    cl.nome AS nome_cliente,
    v.modelo AS modelo_carro,
    v.placa AS placa_carro,
    l.data_saida,
    l.valor_final
FROM locacoes l
JOIN clientes cl ON l.id_cliente = cl.id
JOIN veiculos v ON l.id_veiculo = v.id;

-- View 2: Camada de segurança para listagem
CREATE OR REPLACE VIEW vw_clientes_lista_segura AS
SELECT 
    id AS codigo_cliente,
    nome AS nome_cliente
FROM clientes;


-- TRIGGERS
-- Trigger 1: Armazena histórico sempre que a frota altera o status operacional
CREATE OR REPLACE FUNCTION fn_tg_auditar_status_veiculo()
RETURNS TRIGGER AS $$
BEGIN
    IF OLD.status <> NEW.status THEN
        INSERT INTO log_auditoria_veiculos (id_veiculo, placa, status_antigo, status_novo)
        VALUES (OLD.id, OLD.placa, OLD.status, NEW.status);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tg_auditoria_veiculo
AFTER UPDATE ON veiculos
FOR EACH ROW
EXECUTE FUNCTION fn_tg_auditar_status_veiculo();


-- Trigger 2: Impede locação de carros indisponíveis e atualiza o status se disponível
CREATE OR REPLACE FUNCTION fn_tg_validar_status_locacao()
RETURNS TRIGGER AS $$
DECLARE
    v_status VARCHAR(20);
BEGIN
    SELECT status INTO v_status FROM veiculos WHERE id = NEW.id_veiculo;

    IF v_status <> 'Disponível' THEN
        RAISE EXCEPTION 'Locação Recusada: O veículo consultado está com status "%" e não pode ser alugado.', v_status;
    END IF;

    UPDATE veiculos SET status = 'Locado' WHERE id = NEW.id_veiculo;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tg_validar_status_locacao
BEFORE INSERT ON locacoes
FOR EACH ROW
EXECUTE FUNCTION fn_tg_validar_status_locacao();

--TESTES
--FUNÇÕES
-- Testando Function 1
SELECT fn_calcular_total_estimado(1, 5);

-- Testando Function 2 
SELECT fn_classificar_faixa_preco(9);

-- Testando Function 3
CALL pr_reajustar_tarifas_loop(10.0);
SELECT * FROM categorias; -- Verifique os novos valores gerados

--VIEWS
-- Testando View 1
SELECT * FROM vw_relatorio_geral_locacoes;

-- Testando View 2
SELECT * FROM vw_clientes_lista_segura;

--TRIGGERS
-- Testando Trigger 1 
UPDATE veiculos SET status = 'Manutenção' WHERE id = 3; -- Corolla vai para manutenção
SELECT * FROM log_auditoria_veiculos;

-- Testando Trigger 2
INSERT INTO locacoes (id_veiculo, id_cliente, data_saida) VALUES (4, 1, CURRENT_TIMESTAMP);