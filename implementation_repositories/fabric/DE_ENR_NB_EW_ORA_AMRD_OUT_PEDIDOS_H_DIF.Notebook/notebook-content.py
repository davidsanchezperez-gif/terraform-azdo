# Fabric notebook source

# METADATA ********************

# META {
# META   "kernel_info": {
# META     "name": "synapse_pyspark"
# META   },
# META   "dependencies": {
# META     "lakehouse": {
# META       "default_lakehouse": "d98c5560-f45a-4792-b1c4-3f3d022e5a27",
# META       "default_lakehouse_name": "ENR_FET_LH_EarlyWarnings",
# META       "default_lakehouse_workspace_id": "f5272304-37d2-4db8-bb9c-045b4f556f3b",
# META       "known_lakehouses": [
# META         {
# META           "id": "d98c5560-f45a-4792-b1c4-3f3d022e5a27"
# META         }
# META       ]
# META     },
# META     "environment": {
# META       "environmentId": "6151badc-df33-91ab-4d62-4162a7082c42",
# META       "workspaceId": "00000000-0000-0000-0000-000000000000"
# META     }
# META   }
# META }

# MARKDOWN ********************

# ### **DE_ENR_NB_EW_ORA_AMRD_OUT_PEDIDOS_H_DIF**
# ___
# ###### **Purpose:** Process raw_ORA_AMRD_OUT_PEDIDOS_H_DIF data to enr tables
# ###### **Sources (input tables):**
# - raw_ORA_AMRD_OUT_PEDIDOS_H_DIF
#  
# ###### **Sink Tables (outputs)**:
# - enr_prty_rsk_mntr_rqst
#  
# ###### **Parameters:**
# - worker_global_configuration_location: location of the global configuration yaml file for the framework
# - worker_config_file_location: location of the yaml configuration file to run the framework
# - ent_id: banking id executing the notebook
# - process_name: name of the process to execute
# ___
# ###### **Changelog:**
# - 2026-04-10 | T06835 | Creation of notebook
#  
# ###### **Technical debt**
#  
# ###### **Relevant notes**
# - Creation of notebook - AMR to ENR
# ___

# MARKDOWN ********************

# #### **Session Configuration**
# ___

# CELL ********************

# MAGIC %%configure -f
# MAGIC {
# MAGIC     "driverMemory": "28g",
# MAGIC     "driverCores": 4,
# MAGIC     "executorMemory": "28g",
# MAGIC     "executorCores": 4,
# MAGIC     "conf": {
# MAGIC         "spark.native.enabled": "true",
# MAGIC         "spark.dynamicAllocation.maxExecutors": "2"
# MAGIC     }
# MAGIC }

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# MARKDOWN ********************

# #### **Imports**
# ___

# CELL ********************

from workerFactory import workerfactory
import medallion_framework
import json

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# MARKDOWN ********************

# #### **Variables**
# ___

# PARAMETERS CELL ********************

notebook_parameters = "{\"worker_config_file_location\": \"/lakehouse/default/Files/NB-framework/ENR_EW_raw_ORA_AMRD_OUT_PEDIDOS_H_DIF.yaml\", \"worker_global_configuration_location\": \"/lakehouse/default/Files/NB-framework/worker_global_configuration.yaml\"}"
trigger_id = ""
pipeline_name = ""
batch_timestamp = ""

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# CELL ********************

# Change notebook_parameters from a str to a dict
work_order_parameters = json.loads(notebook_parameters)
if batch_timestamp == "":
    work_order_parameters["batch_timestamp"] = str(spark.sql("SELECT current_timestamp()").first()[0])
else :
    work_order_parameters["batch_timestamp"] = batch_timestamp

# Extract source_table from notebook name
source_table = work_order_parameters["worker_config_file_location"].replace(".yaml", "")
source_table_index = source_table.find("raw_")
if source_table_index != -1:
    source_table = source_table[source_table_index:]
else :
    source_table = ""

# Define entity per input file
source_table_to_ent_id = {
    "raw_ORA_AMRD_OUT_PEDIDOS_H_DIF"   : {"ent_id": "", "guid": "eb8dffe1-6058-4d52-9071-9f3b6b438eee", "up_lim": "30", "src_id": "00"}
}

# Get the ent_id using the dictionary
ent_id             = str(source_table_to_ent_id[source_table]["ent_id"])
guid               = str(source_table_to_ent_id[source_table]["guid"])
src_id             = str(source_table_to_ent_id[source_table]["src_id"])
up_lim             = str(source_table_to_ent_id[source_table]["up_lim"])
batch_timestamp    = work_order_parameters["batch_timestamp"]
process_checkpoint_enr_prty_rsk_mntr_rqst = f"worker_time_checkpoint_{source_table.lower()}_enr_prty_rsk_mntr_rqst_ingestion_timestamp_{guid.lower()}"

print(source_table)
print(ent_id)
print(guid)
print(up_lim)
print(process_checkpoint_enr_prty_rsk_mntr_rqst)

# Get last timestamp
ck_timestamp_enr_prty_rsk_mntr_rqst = str(medallion_framework.get_process_checkpoint(f'{process_checkpoint_enr_prty_rsk_mntr_rqst}'))
up_timestamp_enr_prty_rsk_mntr_rqst = str(
                   spark.sql(
                       f"""select COALESCE(max(ingestion_timestamp),to_timestamp('19000101','yyyyMMdd')) x
                             from (select max(ingestion_timestamp) ingestion_timestamp, RANK() over (order by ingestion_timestamp asc) R
                                     FROM {source_table}
                                    WHERE ingestion_date >= CAST(TO_TIMESTAMP('{ck_timestamp_enr_prty_rsk_mntr_rqst}') AS DATE) AND ingestion_timestamp > TO_TIMESTAMP('{ck_timestamp_enr_prty_rsk_mntr_rqst}')
                              group by ingestion_timestamp
                            ) where R <= {up_lim}
                       """).first()[0]
                  )

work_order_parameters["ck_timestamp_enr_prty_rsk_mntr_rqst"] = ck_timestamp_enr_prty_rsk_mntr_rqst
work_order_parameters["up_timestamp_enr_prty_rsk_mntr_rqst"] = up_timestamp_enr_prty_rsk_mntr_rqst

print(ck_timestamp_enr_prty_rsk_mntr_rqst)
print(up_timestamp_enr_prty_rsk_mntr_rqst)

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# MARKDOWN ********************

# #### **YAML Configuration**

# CELL ********************

yaml_file = """
configuration:
  engine_version: 1.0.0
  config_version: 1.0.0
  process_name: """+source_table+"""
  process_id: """+guid+"""
  process_parameters:
    - name: ck_timestamp_enr_prty_rsk_mntr_rqst
      type: str
    - name: up_timestamp_enr_prty_rsk_mntr_rqst
      type: str

init:
  spark:
    - property: spark.ms.autotune.enabled
      value: 'true'

setup:
  quality_rules: {}

etl:
  - name: Load Data to enr_prty_rsk_mntr_rqst
    retry:
      number_of_retries: 1
      delay: 5

    transform:
      dataset:
        sql:
          type: dataframe
          alias: """+source_table+"""
          expression: >
            "WITH CTE0 AS (
                SELECT
                    CONCAT(IDENT, '|', IDPEDIDO) AS prty_rsk_mntr_rqst_id,
                    IDENT as ent_id,
                    IDPEDIDO AS rqst_inl_id,
                    CAST(DTINI AS timestamp) AS prty_rsk_rqst_val_start_dt,
                    timestampadd(DAY, 1, CAST(DTFIM AS timestamp)) AS prty_rsk_rqst_val_end_dt,
                    CONCAT(IDENT, '|', SUBSTRING(IDPNME, 3)) AS prty_id,
                    CAST(DTPEDIDOINI AS timestamp) AS prty_rsk_rqst_start_dt,
                    CAST(DTPEDIDOFIM AS timestamp) AS prty_rsk_rqst_end_dt,
                    ingestion_timestamp,
                    CONCAT(IDENT, '|', IDCLASSERISCO) AS prty_rsk_cla_fnl_cd,
                    CONCAT(IDENT, '|', IDESTADOPD) AS prty_rsk_stts_cd,
                    CONCAT(IDENT, '|', IDLOC) AS prty_rsk_lvl_crn_fnl_cd,
                    CONCAT(IDENT, '|', IDRECOMENDACAO) AS prty_rsk_rcm_fnl_cd,
                    CONCAT(IDENT, '|', IDCARTSEGUIMENTO) AS prty_rsk_mntr_prtf_fnl_cd,
                    XREF AS prty_rsk_ref_id,
                    MTACTIVO AS prty_rsk_assts_amnt,
                    CONCAT(IDENT, '|', IDREGRA, '|', IDCATEGORIA, '|', IDAMBITO) AS prty_rsk_rule_cd,
                    'Null' AS prty_rsk_rcm_cd,
                    'Null' AS prty_rsk_lvl_crn_cd,
                    'Null' AS prty_rsk_cla_cd,
                    'Null' AS prty_rsk_jst_cd,
                    'Null' AS prty_rsk_typ_rqst_1_cd,
                    'Null' AS prty_rsk_typ_rqst_2_cd,
                    'Null' AS prty_rsk_src_id,
                    ROW_NUMBER() OVER ( PARTITION BY IDPEDIDO, IDENT, IDREGRA, IDCATEGORIA, IDAMBITO, DTINI ORDER BY ingestion_timestamp DESC, timestamp DESC) AS RNK_

                FROM raw_ORA_AMRD_OUT_PEDIDOS_H_DIF
                WHERE ingestion_date >= cast(to_timestamp('{{ck_timestamp_enr_prty_rsk_mntr_rqst}}') AS DATE) 
                  AND ingestion_timestamp > to_timestamp('{{ck_timestamp_enr_prty_rsk_mntr_rqst}}')
                  AND ingestion_timestamp <= to_timestamp('{{up_timestamp_enr_prty_rsk_mntr_rqst}}')
                  AND IDAMBITO <> '0'
            )
                SELECT
                    prty_rsk_mntr_rqst_id,
                    ent_id,
                    rqst_inl_id,
                    prty_id,
                    prty_rsk_rqst_start_dt,
                    prty_rsk_rqst_end_dt,
                    ingestion_timestamp,
                    prty_rsk_cla_fnl_cd,
                    prty_rsk_stts_cd,
                    prty_rsk_lvl_crn_fnl_cd,
                    prty_rsk_rcm_fnl_cd,
                    prty_rsk_mntr_prtf_fnl_cd,
                    prty_rsk_ref_id,
                    prty_rsk_assts_amnt,
                    prty_rsk_rule_cd,
                    CAST(REF_DT AS timestamp) AS REF_DT,
                    CASE WHEN REF_DT = prty_rsk_rqst_val_end_dt THEN 1 ELSE 0 END AS del_flg,
                    0 AS rej_flg,
                    prty_rsk_rcm_cd,
                    prty_rsk_lvl_crn_cd,
                    prty_rsk_cla_cd,
                    prty_rsk_jst_cd,
                    prty_rsk_typ_rqst_1_cd,
                    prty_rsk_typ_rqst_2_cd,
                    prty_rsk_src_id
                FROM CTE0
                    LATERAL VIEW explode(array(prty_rsk_rqst_val_start_dt, prty_rsk_rqst_val_end_dt)) AS REF_DT
                WHERE prty_rsk_rqst_val_start_dt <> prty_rsk_rqst_val_end_dt
                    AND REF_DT <= current_date()
                    AND REF_DT <> prty_rsk_rqst_val_end_dt
                    AND RNK_ = 1"

    transformations: {}

    quality_control: {}

    sink:
      type: upsert_versioned_22
      table_name: enr_prty_rsk_mntr_rqst
      parameters:
        join_keys:
          - ent_id
          - rqst_inl_id
          - prty_rsk_rule_cd
        time_dim_column: REF_DT
        ingest_dim_column: ingestion_timestamp
"""

with open(work_order_parameters["worker_config_file_location"], 'w') as file: # file would be created if not exists
  file.write(yaml_file)

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# MARKDOWN ********************

# #### **Engine Execution**

# CELL ********************

#Engine setup
engine = workerfactory.WorkerFactory(spark,mssparkutils,medallion_framework,verbose=False)
results = None

try:
    print(f"{ck_timestamp_enr_prty_rsk_mntr_rqst} up to {up_timestamp_enr_prty_rsk_mntr_rqst}")
    if (ck_timestamp_enr_prty_rsk_mntr_rqst >= up_timestamp_enr_prty_rsk_mntr_rqst):
        print(f"No data update — checkpoint '{process_checkpoint_enr_prty_rsk_mntr_rqst}' already up-to-date at {ck_timestamp_enr_prty_rsk_mntr_rqst}")

    else:
        #Engine Run
        results = engine.run(work_order_parameters, raise_exception=True, send_finish_notification=False)
 
        if(results["job_status"] == workerfactory.WorkerFactoryJobStatus.SUCCESS.name):
            if ck_timestamp_enr_prty_rsk_mntr_rqst < up_timestamp_enr_prty_rsk_mntr_rqst:
                print(f"Job Succeeded - Checkpoint updated for process: {process_checkpoint_enr_prty_rsk_mntr_rqst} at {up_timestamp_enr_prty_rsk_mntr_rqst}")
                medallion_framework.update_process_checkpoint(process_name=process_checkpoint_enr_prty_rsk_mntr_rqst, process_end_date=up_timestamp_enr_prty_rsk_mntr_rqst)

    print(json.dumps(results, indent=4, default=str))

except Exception as error:
    raise Exception(f"Job Failed - Details: {error}")

finally:
    engine.send_finish_notification()

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }
