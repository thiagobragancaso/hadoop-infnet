import glob
import requests
from requests.exceptions import HTTPError
import pandas as pd
from google.cloud import storage
from google.cloud.exceptions import Conflict
from io import BytesIO
import zipfile


def get_data(year: int | str) -> None:
    BASE_URL = (
        'https://aplicacoes.mds.gov.br/sagi/servicos/misocial/?fq=anomes_s:{}'
        '*&fl=codigo_ibge%2Canomes_s%2Cqtd_familias_beneficiarias_bolsa_familia_s'
        '%2Cvalor_repassado_bolsa_familia_s%2Cpbf_vlr_medio_benef_f'
        '&fq=valor_repassado_bolsa_familia_s%3A*&q=*%3A*'
        '&rows=100000&sort=anomes_s%20desc%2C%20codigo_ibge%20asc&wt=csv'
    )

    url = BASE_URL.format(year)
    
    try:
        response = requests.get(url)
        response.raise_for_status()
    except HTTPError as http_err:
        print(f'HTTP error occurred: {http_err}')
    except Exception as err:
        print(f'Other error occurred: {err}')

    with open(f'data/raw/bf_data/data_{year}.csv', 'wb') as f:
        f.write(response.content)

    print(f'Data saved for {year}')


def upload_data_to_gcp(file_path: str, bucket_name: str, blob_name: str) -> None:
    client = storage.Client()

    try:
        bucket = client.create_bucket(bucket_name)
        print(f"Bucket '{bucket_name}' was created successfully!")
    except Conflict:
        print(f"Bucket '{bucket_name}' already exists. Using the existing bucket.")
        bucket = client.bucket(bucket_name)
    except Exception as e:
        print(f"Error creating/accessing bucket '{bucket_name}': {e}")
    

    # Upload do arquivo para o bucket
    try:
        blob = bucket.blob(blob_name)
        blob.upload_from_filename(file_path)
        print(f"File '{file_path}' uploaded successfully to '{bucket_name}/{blob_name}'")
    except Exception as e:
        print(f"Error uploading file '{file_path}': {e}")


def get_ibge_data() -> None:
    url = 'https://geoftp.ibge.gov.br/organizacao_do_territorio/estrutura_territorial/divisao_territorial/2024/DTB_2024.zip'
    response = requests.get(url)
    zip_ref = zipfile.ZipFile(BytesIO(response.content))
    zip_ref.extractall()
    df = pd.read_excel('RELATORIO_DTB_BRASIL_2024_MUNICIPIOS.xls', sheet_name='DTB_Municípios', skiprows=6, dtype='object')

    column_names = {
        'UF': 'cd_uf',
        'Nome_UF': 'ds_uf',
        'Município': 'cd_municipio',
        'Código Município Completo': 'cd_municipio_completo',
        'Nome_Município': 'ds_municipio'
    }

    df = df[list(column_names.keys())]
    df = df.rename(columns=column_names)

    df.to_parquet('data/raw/ibge_data/data.parquet')


if __name__ == "__main__":
    
    BUCKET_NAME = 'hadoop-infnet-bucket'

    for year in range(2004, 2026, 1):
        get_data(year)

    files = glob.glob('data/raw/bf_data/*.csv')
    for file in files:
        blob_name = f'0-raw/bf_data/{file.split('/')[-1]}'
        upload_data_to_gcp(file, BUCKET_NAME, blob_name)
    
    get_ibge_data()

    files = glob.glob('data/raw/ibge_data/*.parquet')
    for file in files:
        blob_name = f'0-raw/ibge_data/{file.split('/')[-1]}'
        upload_data_to_gcp(file, BUCKET_NAME, blob_name)
