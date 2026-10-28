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

# ### **DE_ENR_NB_ENR_PEDIDOS_CI**
# ___
# ###### **Purpose:** Notebook for EW_ORA_AMRD_OUT_PEDIDOS_H_DIF first load
# ###### **Sources (input tables):** 
# - raw_ORA_AMRD_OUT_PEDIDOS_H_DIF
# 
# ###### **Sink Tables (outputs)**: 
# - enr_prty_rsk_mntr_rqst
# - mdfrw_ctrl_processcheckpoint 
# 
# ###### **Parameters:**
# ___
# ###### **Changelog:**
# - yyyy-mm-dd | user_A | Baseline creation
# 
# ###### **Technical debt**
# - table_example_AB - technical debt - description
# ###### **Relevant notes**
# - describe any relevant note to the notebook processing
# ___

# CELL ********************

from workerFactory import workerfactory
import medallion_framework

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# MARKDOWN ********************

# #### Initial Load

# CELL ********************

# MAGIC %%sql
# MAGIC DELETE FROM mdfrw_ctrl_processcheckpoint 
# MAGIC WHERE process_name = 'worker_time_checkpoint_raw_ora_amrd_out_pedidos_h_dif_enr_prty_rsk_mntr_rqst_ingestion_timestamp_eb8dffe1-6058-4d52-9071-9f3b6b438eee';
# MAGIC 
# MAGIC TRUNCATE TABLE enr_prty_rsk_mntr_rqst

# METADATA ********************

# META {
# META   "language": "sparksql",
# META   "language_group": "synapse_pyspark"
# META }

# CELL ********************

# MAGIC %%sql
# MAGIC insert into enr_prty_rsk_mntr_rqst
# MAGIC WITH CTE0 AS (
# MAGIC     SELECT
# MAGIC         ingestion_timestamp AS ctrl_start_dt,
# MAGIC         NULL AS ctrl_end_dt,
# MAGIC         ingestion_timestamp AS ctrl_updt_dt,
# MAGIC         IDENT as ent_id,
# MAGIC         deleted_flag AS del_flg,
# MAGIC         0 as rej_flg,
# MAGIC         CONCAT(IDENT, '|', IDPEDIDO) AS prty_rsk_mntr_rqst_id,
# MAGIC         IDPEDIDO AS rqst_inl_id,
# MAGIC         CAST(DTINI AS timestamp) AS prty_rsk_rqst_val_start_dt,
# MAGIC         CAST(DTFIM AS timestamp) AS prty_rsk_rqst_val_end_dt,
# MAGIC         CASE WHEN DTINI = DTFIM 
# MAGIC             AND COUNT ( IDPNME) OVER (PARTITION BY IDPNME ORDER BY IDPNME ) = 1
# MAGIC                 THEN 1 ELSE 0 END AS Dups,
# MAGIC         CONCAT(IDENT, '|', SUBSTRING(IDPNME, 3)) AS prty_id,
# MAGIC         CAST(DTPEDIDOINI AS timestamp) AS prty_rsk_rqst_start_dt,
# MAGIC         CAST(DTPEDIDOFIM AS timestamp) AS prty_rsk_rqst_end_dt,
# MAGIC         CONCAT(IDENT, '|', IDCLASSERISCO) AS prty_rsk_cla_fnl_cd,
# MAGIC         CONCAT(IDENT, '|', IDESTADOPD) AS prty_rsk_stts_cd,
# MAGIC         CONCAT(IDENT, '|', IDLOC) AS prty_rsk_lvl_crn_fnl_cd,
# MAGIC         CONCAT(IDENT, '|', IDRECOMENDACAO) AS prty_rsk_rcm_fnl_cd,
# MAGIC         CONCAT(IDENT, '|', IDCARTSEGUIMENTO) AS prty_rsk_mntr_prtf_fnl_cd,
# MAGIC         XREF AS prty_rsk_ref_id,
# MAGIC         MTACTIVO AS prty_rsk_assts_amnt,
# MAGIC         CONCAT(IDENT, '|', IDREGRA, '|', IDCATEGORIA, '|', IDAMBITO) AS prty_rsk_rule_cd,
# MAGIC         ROW_NUMBER () OVER ( PARTITION BY IDENT, IDPEDIDO, IDREGRA, IDCATEGORIA, IDAMBITO, DTINI ORDER BY ingestion_timestamp DESC, update_timestamp DESC ) AS rnk,
# MAGIC             hash(
# MAGIC                 CAST(DTPEDIDOINI AS timestamp),
# MAGIC                 CAST(DTPEDIDOFIM AS timestamp),
# MAGIC                 CONCAT(IDENT, '|', IDCLASSERISCO),
# MAGIC                 CONCAT(IDENT, '|', IDESTADOPD),
# MAGIC                 CONCAT(IDENT, '|', IDLOC),
# MAGIC                 CONCAT(IDENT, '|', IDRECOMENDACAO),
# MAGIC                 CONCAT(IDENT, '|', IDCARTSEGUIMENTO),
# MAGIC                 XREF,
# MAGIC                 MTACTIVO
# MAGIC             ) AS attr_hash
# MAGIC     FROM raw_ORA_AMRD_OUT_PEDIDOS_H_DIF
# MAGIC     WHERE IDAMBITO <> '0'
# MAGIC         AND ingestion_timestamp >= '2026-07-30 17:55:37.631740'
# MAGIC )
# MAGIC , changes AS (
# MAGIC     SELECT *,
# MAGIC            LAG(attr_hash) OVER ( PARTITION BY prty_rsk_mntr_rqst_id, prty_rsk_rule_cd ORDER BY prty_rsk_rqst_val_start_dt ) AS prev_hash
# MAGIC     FROM CTE0
# MAGIC     WHERE Dups = 0
# MAGIC         AND rnk = 1
# MAGIC )
# MAGIC , flagged AS (
# MAGIC     SELECT *,
# MAGIC         CASE
# MAGIC             WHEN prev_hash IS NULL THEN 1
# MAGIC             WHEN attr_hash <> prev_hash THEN 1
# MAGIC             ELSE 0
# MAGIC         END AS change_detected
# MAGIC     FROM changes
# MAGIC )
# MAGIC , versioned AS (
# MAGIC     SELECT *,
# MAGIC            SUM(change_detected) OVER ( PARTITION BY prty_rsk_mntr_rqst_id, prty_rsk_rule_cd ORDER BY prty_rsk_rqst_val_start_dt ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW ) AS scd_version
# MAGIC     FROM flagged
# MAGIC )
# MAGIC , reprocess_cte AS (
# MAGIC     SELECT *
# MAGIC         , ROW_NUMBER() OVER ( PARTITION BY prty_rsk_mntr_rqst_id, prty_rsk_rule_cd, prty_rsk_rqst_val_start_dt ORDER BY ctrl_start_dt DESC ) AS rn
# MAGIC         , COUNT(*) OVER ( PARTITION BY prty_rsk_mntr_rqst_id, prty_rsk_rule_cd ) AS cnt_versions
# MAGIC     FROM versioned
# MAGIC     WHERE change_detected = 1
# MAGIC )
# MAGIC SELECT
# MAGIC     MD5(CONCAT_WS(ent_id,rqst_inl_id,prty_rsk_rule_cd,del_flg,rej_flg,prty_rsk_rqst_val_start_dt,prty_rsk_mntr_rqst_id,prty_id,prty_rsk_rqst_start_dt,prty_rsk_rqst_end_dt,prty_rsk_cla_fnl_cd,prty_rsk_stts_cd,prty_rsk_lvl_crn_fnl_cd,prty_rsk_rcm_fnl_cd,prty_rsk_mntr_prtf_fnl_cd,prty_rsk_ref_id,prty_rsk_assts_amnt)) as sk_enr_prty_rsk_mntr_rqst,
# MAGIC     ctrl_start_dt,
# MAGIC     NULL AS ctrl_end_dt,
# MAGIC     prty_rsk_rqst_val_start_dt AS ref_start_dt,
# MAGIC     CASE WHEN cnt_versions = 1 THEN prty_rsk_rqst_val_end_dt
# MAGIC         ELSE LEAD(prty_rsk_rqst_val_start_dt) OVER ( PARTITION BY prty_rsk_mntr_rqst_id, prty_rsk_rule_cd ORDER BY prty_rsk_rqst_val_start_dt )
# MAGIC             END AS ref_end_dt,
# MAGIC     CASE WHEN cnt_versions = 1 AND prty_rsk_rqst_val_end_dt = TIMESTAMP('9000-12-31 00:00:00') THEN 1
# MAGIC         WHEN cnt_versions > 1
# MAGIC             AND LEAD(prty_rsk_rqst_val_start_dt) OVER ( PARTITION BY prty_rsk_mntr_rqst_id, prty_rsk_rule_cd ORDER BY prty_rsk_rqst_val_start_dt ) IS NULL
# MAGIC         THEN 1
# MAGIC     ELSE 0 END AS ctrl_state,
# MAGIC     ctrl_updt_dt,
# MAGIC     prty_rsk_rqst_val_start_dt AS ref_last_dt,
# MAGIC     ent_id,
# MAGIC     del_flg,
# MAGIC     rej_flg,
# MAGIC     prty_rsk_mntr_rqst_id,
# MAGIC     rqst_inl_id,
# MAGIC     prty_id,
# MAGIC     prty_rsk_rqst_start_dt,
# MAGIC     prty_rsk_rqst_end_dt,
# MAGIC     prty_rsk_cla_fnl_cd,
# MAGIC     prty_rsk_stts_cd,
# MAGIC     prty_rsk_lvl_crn_fnl_cd,
# MAGIC     prty_rsk_rcm_fnl_cd,
# MAGIC     prty_rsk_mntr_prtf_fnl_cd,
# MAGIC     prty_rsk_ref_id,
# MAGIC     prty_rsk_assts_amnt,
# MAGIC     prty_rsk_rule_cd,
# MAGIC     'Null' AS prty_rsk_rcm_cd,
# MAGIC     'Null' AS prty_rsk_lvl_crn_cd,
# MAGIC     'Null' AS prty_rsk_cla_cd,
# MAGIC     'Null' AS prty_rsk_jst_cd,
# MAGIC     'Null' AS prty_rsk_typ_rqst_1_cd,
# MAGIC     'Null' AS prty_rsk_typ_rqst_2_cd,
# MAGIC     'Null' AS prty_rsk_src_id
# MAGIC 
# MAGIC FROM reprocess_cte
# MAGIC WHERE rn = 1

# METADATA ********************

# META {
# META   "language": "sparksql",
# META   "language_group": "synapse_pyspark"
# META }

# MARKDOWN ********************

# #### Reset checkpoint and insert checkpoint from CI

# CELL ********************

engine = workerfactory.WorkerFactory(spark,mssparkutils,medallion_framework,verbose=False)

process_checkpoint_enr_prty_rsk_mntr_rqst = 'worker_time_checkpoint_raw_ora_amrd_out_pedidos_h_dif_enr_prty_rsk_mntr_rqst_ingestion_timestamp_eb8dffe1-6058-4d52-9071-9f3b6b438eee'

ck_ts = medallion_framework.get_process_checkpoint(
    process_checkpoint_enr_prty_rsk_mntr_rqst
)

up_ts = str(
    spark.sql(
        f"""select max(ctrl_start_dt) as last_processed_date 
                from enr_prty_rsk_mntr_rqst
        """).first()[0]
    )

up_timestamp_enr_prty_rsk_mntr_rqst = up_ts
medallion_framework.update_process_checkpoint(
        process_name=process_checkpoint_enr_prty_rsk_mntr_rqst, 
        process_end_date=up_timestamp_enr_prty_rsk_mntr_rqst)

engine.send_finish_notification()

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }
