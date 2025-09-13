CREATE DATABASE analytics;

USE analytics;

CREATE EXTERNAL TABLE tb_bolsa_familia (
    cd_ibge STRING, 
    dt_ano_mes STRING,
    qt_familias_beneficiadas BIGINT,
    vl_repassado DOUBLE,
    vl_medio_beneficios DOUBLE
)
ROW FORMAT DELIMITED
FIELDS TERMINATED BY ','
STORED AS TEXTFILE
LOCATION '/user/thiago_braganca/data/bf_data'
TBLPROPERTIES ("skip.header.line.count"="1")
;

CREATE EXTERNAL TABLE tb_ibge_municipios (
    cd_uf STRING,
    ds_uf STRING,
    cd_municipio STRING,
    cd_municipio_completo STRING,
    ds_municipio STRING
)
STORED AS PARQUET
LOCATION '/user/thiago_braganca/data/ibge_data'
;


/*
    Perguntas Analíticas
*/
-- Quais foram os 10 meses em que houveram a maior quantidade de valores repassados?
SELECT
    dt_ano_mes
  , ROUND(SUM(vl_repassado), 2) AS vl_total_repassado
FROM tb_bolsa_familia
GROUP BY dt_ano_mes
ORDER BY vl_total_repassado DESC
LIMIT 10;

-- Quais foram os top 5 municípios que, ao longo de 21 anos, receberam os maiores repasses do programa?
SELECT
    ibge.ds_municipio
  , ROUND(SUM(bf.vl_repassado), 2) AS vl_total_repassado
FROM tb_bolsa_familia AS bf
LEFT JOIN tb_ibge_municipios AS ibge
    ON bf.cd_ibge = SUBSTR(ibge.cd_municipio_completo, 1, 6)
GROUP BY ibge.ds_municipio
ORDER BY vl_total_repassado DESC
LIMIT 5;

-- Qual estado possui a maior quantidade de famílias beneficiárias em Jan/25?
SELECT
    ibge.ds_uf
  , SUM(bf.qt_familias_beneficiadas) AS qt_familias_beneficiadas
FROM tb_bolsa_familia AS bf
LEFT JOIN tb_ibge_municipios AS ibge
    ON bf.cd_ibge = SUBSTR(ibge.cd_municipio_completo, 1, 6)
WHERE bf.dt_ano_mes = '202501'
GROUP BY ibge.ds_uf
ORDER BY qt_familias_beneficiadas DESC
LIMIT 1;

-- Qual mês/estado que teve a maior valor médio de benefícios?
SELECT
    bf.dt_ano_mes
  , ibge.ds_uf
  , MAX(bf.vl_medio_beneficios) AS vl_medio_beneficios
FROM tb_bolsa_familia AS bf
LEFT JOIN tb_ibge_municipios AS ibge
    ON bf.cd_ibge = SUBSTR(ibge.cd_municipio_completo, 1, 6)
GROUP BY bf.dt_ano_mes, ibge.ds_uf
ORDER BY vl_medio_beneficios DESC
LIMIT 1;

-- Qual é número de munícipios com famílias associadas ao programa por estado?
SELECT
    ibge.ds_uf
  , SUM(bf.qt_familias_beneficiadas) AS qt_familias_beneficiadas
FROM tb_bolsa_familia AS bf
LEFT JOIN tb_ibge_municipios AS ibge
    ON bf.cd_ibge = SUBSTR(ibge.cd_municipio_completo, 1, 6)
GROUP BY ibge.ds_uf;