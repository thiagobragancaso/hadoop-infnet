# Trabalho de Conclusão de Curso - Infraestrutura Hadoop (Instituto Infnet)

**Professor**: André Ormastroni Victor\
**Aluno**: Thiago Bragança Soares de Oliveira

## 1. Introdução
O presente relatório visa apresentar o trabalho de conclusão do curso Infraestrutura Hadoop do curso de Pós Graduação MIT - Armazenamento e Processamento Distribuído em Big Data do Instituto Infnet.

A proposta de trabalho apresentada pelo professor era que os alunos definissem um tema e elaborassem uma análise de dados em cima das baes escolhidas utilizando para isso a infraestrutura Hadoop + Hive.

Como tema do presente projeto foi escolhido o Programa de Bolsa Família do governo brasileiro a fim de serem feitas perguntas e análises em cima das informações públicas disponíveis

## 2. Fontes de Dados

### 2.1 Bolsa Família

URL: https://dados.gov.br/dados/conjuntos-dados/bolsa-familia

|                 **Coluna**                 |                              **Descrição**                             |
|------------------------------------------|----------------------------------------------------------------------|
| ibge                                       | Código ibge do município                                               |
| anomes                                     | Ano e mês de referência                                                |
| qtd_familias_beneficiarias_bolsa_familia_s | Quantidade de famílias beneficiárias do Programa Bolsa Família         |
| valor_repassado_bolsa_familia_s            | Valor repassado para pagamento de benefícios do Programa Bolsa Família |
| pbf_vlr_medio_benef_f                      | Valor médio dos benefícios pagos do Programa Bolsa Família             |


### 2.2 Municípios IBGE

URL: https://www.ibge.gov.br/explica/codigos-dos-municipios.php

| Coluna | Descrição |
|--------|-----------|
| UF                                   | Código IBGE da Unidade Federativa |
| Nome_UF                              | Nome da Unidade Federativa (Estado) |
| Região Geográfica Intermediária      | Código IBGE da região geográfica intermediária |
| Nome Região Geográfica Intermediária | Nome da região geográfica intermediária |
| Região Geográfica Imediata           | Código IBGE da região geográfica imediata |
| Nome Região Geográfica Imediata      | Nome da região geográfica imediata |
| Município                            | Código IBGE do município |
| Código Município Completo            | Código IBGE completo do munícipio (com dígito verificador) |
| Nome_Município                       | Nome do município |


## 3. Pipeline ETL

Primeiramente foi executado o script `src/hadoop_infnet/data-ingestion.py` a fim de realizar o download dos arquivos contindos na web e carregá-los no bucket da GCP.

Após execução dos dados, todos os arquivos foram ingeridos em uma camada `raw` no ambiente da nuvem da GCP.

![bucket-gcp](imgs/bucket-gcp.png)

Com os dados já ingeridos e com o cluster do dataproc já criado com o hadoop e hive instalado, o próximo passo foi se conectar com a máquina via ssh e realizar a carga dos dados no `hdfs` e realizar a criação das tabelas nas quais iremos trabalhar.

![gcloud-copy](imgs/gcloud-copy.png)

![hdfs-copy](imgs/hdfs-copy.png)

Para toda comunicação com o hive foi utilizado o `beeline`. Sendo assim, o seguinte comando foi executado no `sheel` afim de estabelecer uma conexão:

```bash
beeline -u jdbc:hive2://localhost:10000/default -n thiago_braganca@cluster-infnet-m -d org.apache.hive.jdbc.HiveDriver
```
E em seguida foi criado um database chamado `analytics`.

![connect-beeline](imgs/connect-beeline.png)

Com o database criado, foram executadas as intruções DDL da tabelas

```sql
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
```

```sql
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
```

![show-tables](imgs/show-tables.png)

Todos os scripts utilizados para conexão com o hive e carga dos arquivos no hdfs estão presentes no script `scripts/setup_dataproc_cluster.sh`.

Já todas as queries de criação das tabelas no hive estão contidas no arquivo `scripts/create_tables.sql`.

## 4. Análises
Seguem as perguntas feitas e as suas respostas.

1. Quais foram os 10 meses em que houveram a maior quantidade de valores repassados?
   
*Query*:

```sql
SELECT
    dt_ano_mes
  , ROUND(SUM(vl_repassado), 2) AS vl_total_repassado
FROM tb_bolsa_familia
GROUP BY dt_ano_mes
ORDER BY vl_total_repassado DESC
LIMIT 10;
```

*Resultado*:

![1-pergunta](imgs/1-pergunta.png)

2. Quais foram os top 5 municípios que, ao longo de 21 anos, receberam os maiores repasses do programa?

*Query*:

```sql
SELECT
    ibge.ds_municipio
  , ROUND(SUM(bf.vl_repassado), 2) AS vl_total_repassado
FROM tb_bolsa_familia AS bf
LEFT JOIN tb_ibge_municipios AS ibge
    ON bf.cd_ibge = SUBSTR(ibge.cd_municipio_completo, 1, 6)
GROUP BY ibge.ds_municipio
ORDER BY vl_total_repassado DESC
LIMIT 5;
```

*Resultado*:

![2-pergunta](imgs/2-pergunta.png)

3. Qual estado possui a maior quantidade de famílias beneficiárias em Jan/25?

*Query*:

```sql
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
```

*Resultado*:

![3-pergunta](imgs/3-pergunta.png)

4. Qual mês/estado que teve a maior valor médio de benefícios?

*Query*:

```sql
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
```

*Resultado*:

![4-pergunta](imgs/4-pergunta.png)

5. Qual é número de munícipios com famílias associadas ao programa por estado?

*Query*:

```sql
SELECT
    ibge.ds_uf
  , SUM(bf.qt_familias_beneficiadas) AS qt_familias_beneficiadas
FROM tb_bolsa_familia AS bf
LEFT JOIN tb_ibge_municipios AS ibge
    ON bf.cd_ibge = SUBSTR(ibge.cd_municipio_completo, 1, 6)
GROUP BY ibge.ds_uf;
```

*Resultado*:

![5-pergunta](imgs/5-pergunta.png)


## 5. Próximos Passos

Como próximos passos do projeto podemos analisar o IDGH de cada um dos municípios e melhorar a infraestrutura do projeto utilizando IaC por meio do Terraform.