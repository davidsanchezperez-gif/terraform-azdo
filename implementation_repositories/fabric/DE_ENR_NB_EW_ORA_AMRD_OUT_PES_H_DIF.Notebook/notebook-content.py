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

# ### **DE_ENR_NB_EW_ORA_AMRD_OUT_PES_H_DIF**
# ___
# ###### **Purpose:** Process raw_ORA_AMRD_OUT_PES_H_DIF data to enr tables
# ###### **Sources (input tables):**
# - raw_ORA_AMRD_OUT_PES_H_DIF
#  
# ###### **Sink Tables (outputs)**:
# - enr_prty_rsk_mntr_sheet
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
# META   "language_group": "synapse_pyspark",
# META   "frozen": false,
# META   "editable": true
# META }

# CELL ********************

from workerFactory import workerfactory
import medallion_framework
import json

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# PARAMETERS CELL ********************

notebook_parameters = "{\"worker_config_file_location\": \"/lakehouse/default/Files/NB-framework/ENR_EW_raw_ORA_AMRD_OUT_PES_H_DIF.yaml\", \"worker_global_configuration_location\": \"/lakehouse/default/Files/NB-framework/worker_global_configuration.yaml\"}"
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
    "raw_ORA_AMRD_OUT_PES_H_DIF"   : {"ent_id": "", "guid": "33e224f4-3c7a-44fc-a189-8ce9f4226746", "up_lim": "30", "src_id": "00"}
}

# Get the ent_id using the dictionary
ent_id             = str(source_table_to_ent_id[source_table]["ent_id"])
guid               = str(source_table_to_ent_id[source_table]["guid"])
src_id             = str(source_table_to_ent_id[source_table]["src_id"])
up_lim             = str(source_table_to_ent_id[source_table]["up_lim"])
batch_timestamp    = work_order_parameters["batch_timestamp"]
process_checkpoint_enr_prty_rsk_mntr_sheet = f"worker_time_checkpoint_{source_table.lower()}_enr_prty_rsk_mntr_sheet_ingestion_timestamp_{guid.lower()}" #colocar o nome da tabela final

print(source_table)
print(ent_id)
print(guid)
print(up_lim)
print(process_checkpoint_enr_prty_rsk_mntr_sheet)

# Get last timestamp
ck_timestamp_enr_prty_rsk_mntr_sheet = str(medallion_framework.get_process_checkpoint(f'{process_checkpoint_enr_prty_rsk_mntr_sheet}'))
up_timestamp_enr_prty_rsk_mntr_sheet = str(
                   spark.sql(
                       f"""select COALESCE(max(ingestion_timestamp),to_timestamp('19000101','yyyyMMdd')) x
                             from (select max(ingestion_timestamp) ingestion_timestamp, RANK() over (order by ingestion_timestamp asc) R
                                     FROM {source_table}
                                    WHERE ingestion_date >= CAST(TO_TIMESTAMP('{ck_timestamp_enr_prty_rsk_mntr_sheet}') AS DATE) AND ingestion_timestamp > TO_TIMESTAMP('{ck_timestamp_enr_prty_rsk_mntr_sheet}')
                              group by ingestion_timestamp
                            ) where R <= {up_lim}
                       """).first()[0]
                  )

work_order_parameters["ck_timestamp_enr_prty_rsk_mntr_sheet"] = ck_timestamp_enr_prty_rsk_mntr_sheet
work_order_parameters["up_timestamp_enr_prty_rsk_mntr_sheet"] = up_timestamp_enr_prty_rsk_mntr_sheet

print(ck_timestamp_enr_prty_rsk_mntr_sheet)
print(up_timestamp_enr_prty_rsk_mntr_sheet)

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
    - name: ck_timestamp_enr_prty_rsk_mntr_sheet
      type: str
    - name: up_timestamp_enr_prty_rsk_mntr_sheet
      type: str

init:
  spark:
    - property: spark.ms.autotune.enabled
      value: 'true'

setup:
  quality_rules: {}

etl:
  - name: Load Data to ENR_PRTY_RSK_MNTR_SHEET
    retry:
      number_of_retries: 2
      delay: 5

    transform:
      dataset:
        sql:
          type: dataframe
          alias: """+source_table+"""
          expression: >
            "SELECT
                  CONCAT(IDENT, '|', SUBSTRING(IDPNME, 3)) AS prty_id,
                  IDENT AS ent_id,
                  SUBSTRING(IDPNME, 3) AS prty_inl_id,
                  deleted_flag AS del_flg,
                  0 as rej_flg,
                  CAST(JODIA AS TIMESTAMP) AS prty_rsk_sheet_crrt_dt,
                  CONCAT(IDENT, '|', IDFORUM) AS prty_rsk_forum_cd,
                  CONCAT( IDENT, '|', IDLOCFINAL ) AS prty_rsk_lvl_crn_fnl_cd,
                  CONCAT( IDENT, '|', IDCLASSERISCOFINAL) AS prty_rsk_cla_fnl_cd,
                  IDCLASSERISCONFORC AS prty_rsk_cla_non_frcd_id,
                  INCLASSERISCOFORC AS prty_rsk_cla_frcd_idct,
                  CAST(DTFORCAGEM AS TIMESTAMP) AS prty_rsk_cla_ovrrd_dt,
                  CONCAT( IDENT, '|', IDRECOMENDACAOFINAL ) AS prty_rsk_rcm_fnl_cd,
                  LICOMPRECOMENDACAO AS prty_rsk_rcm_nm,
                  CAST(DTRECOMENDACAO AS TIMESTAMP) AS prty_rsk_rcm_dt,
                  CAST(CASE WHEN LEFT(DTREVISAO, 4) = '0001' THEN '1900-01-01 00:00:00.000000000' ELSE DTREVISAO END AS TIMESTAMP) AS prty_rsk_rcm_rev_dt,
                  CONCAT(IDENT, '|', IDCARTSEGUIMENTOFINAL) AS prty_rsk_mntr_prtf_fnl_cd,
                  ingestion_timestamp

              FROM """+source_table+"""
              WHERE ingestion_date >= cast(to_timestamp('{{ck_timestamp_enr_prty_rsk_mntr_sheet}}') AS DATE) AND
                  ingestion_timestamp > to_timestamp('{{ck_timestamp_enr_prty_rsk_mntr_sheet}}') AND
                  ingestion_timestamp <= to_timestamp('{{up_timestamp_enr_prty_rsk_mntr_sheet}}') "

    transformations: {}

    quality_control: {}

    sink:
      type: upsert_versioned_22
      table_name: enr_prty_rsk_mntr_sheet
      parameters:
        join_keys:
          - ent_id
          - prty_inl_id
        time_dim_column: prty_rsk_sheet_crrt_dt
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
    print(f"{ck_timestamp_enr_prty_rsk_mntr_sheet} up to {up_timestamp_enr_prty_rsk_mntr_sheet}")
    if (ck_timestamp_enr_prty_rsk_mntr_sheet >= up_timestamp_enr_prty_rsk_mntr_sheet):
        print(f"No data update — checkpoint '{process_checkpoint_enr_prty_rsk_mntr_sheet}' already up-to-date at {ck_timestamp_enr_prty_rsk_mntr_sheet}")
 
    else:
        #Engine Run
        results = engine.run(work_order_parameters, raise_exception=True, send_finish_notification=False)
 
        if(results["job_status"] == workerfactory.WorkerFactoryJobStatus.SUCCESS.name):
            if ck_timestamp_enr_prty_rsk_mntr_sheet < up_timestamp_enr_prty_rsk_mntr_sheet:
                print(f"Job Succeeded - Checkpoint updated for process: {process_checkpoint_enr_prty_rsk_mntr_sheet} at {up_timestamp_enr_prty_rsk_mntr_sheet}")
                medallion_framework.update_process_checkpoint(process_name=process_checkpoint_enr_prty_rsk_mntr_sheet, process_end_date=up_timestamp_enr_prty_rsk_mntr_sheet)
 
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
