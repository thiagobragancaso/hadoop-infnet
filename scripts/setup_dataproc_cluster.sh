hdfs dfs -mkdir -p /user/thiago_braganca # Criar uma variável para isso
hdfs dfs -mkdir data
mkdir data

gcloud storage cp -r gs://hadoop-infnet-bucket/0-raw/* data

hdfs dfs -put -f data/* data

beeline -u jdbc:hive2://localhost:10000/default -n thiago_braganca@cluster-infnet-m -d org.apache.hive.jdbc.HiveDriver