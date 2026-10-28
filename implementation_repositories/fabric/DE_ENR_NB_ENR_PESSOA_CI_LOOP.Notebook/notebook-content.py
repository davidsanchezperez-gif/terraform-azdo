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

# ### **DE_ENR_NB_ENR_PESSOA_CI**
# ___
# ###### **Purpose:** Notebook for EW_ORA_AMRD_OUT_PES_H_DIF first load using a loop
# 
# ###### **Sources (input tables):** 
# - raw_ORA_AMRD_OUT_PES_H_DIF
# 
# ###### **Sink Tables (outputs)**: 
# - enr_prty_rsk_mntr_sheet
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
# - 1º processing using a loop for enr_prty_rsk_mntr_sheet table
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
# MAGIC         "spark.dynamicAllocation.maxExecutors": "2",
# MAGIC         "spark.driver.maxResultSize": "4g"
# MAGIC     }
# MAGIC }

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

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

engine = workerfactory.WorkerFactory(spark,mssparkutils,medallion_framework,verbose=False)

process_checkpoint = "worker_time_checkpoint_raw_ora_amrd_out_pes_h_dif_enr_prty_rsk_mntr_sheet_ingestion_timestamp_33e224f4-3c7a-44fc-a189-8ce9f4226746"

def get_next_batch(process_checkpoint):

    ck_ts = str(medallion_framework.get_process_checkpoint( process_checkpoint ))

    if ck_ts is None:
        ck_ts = "1900-01-01 00:00:00" #retirar

    up_ts = str(
        spark.sql(
            f"""select COALESCE(max(ingestion_timestamp),to_timestamp('19000101','yyyyMMdd')) x
                    from (select max(ingestion_timestamp) ingestion_timestamp, RANK() over (order by ingestion_timestamp asc) R
                            FROM raw_ORA_AMRD_OUT_PES_H_DIF
                        WHERE ingestion_date >= CAST(TO_TIMESTAMP('{ck_ts}') AS DATE) AND ingestion_timestamp > TO_TIMESTAMP('{ck_ts}')
                    group by ingestion_timestamp
                ) where R <= 20
            """).first()[0]
        )

    return ck_ts, up_ts

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# CELL ********************

def process_batch(ck_ts, up_ts):
    #---------------------------------------------History--------------------------------------------------------
    spark.sql(f"""---history_data
    CREATE OR REPLACE TEMP VIEW scd2_result AS
    WITH historical AS (
        SELECT
            ent_id,
            prty_inl_id,
            ctrl_start_dt,
            ctrl_end_dt,
            del_flg,
            rej_flg,
            ctrl_updt_dt,
            prty_id,
            CAST(ref_start_dt AS TIMESTAMP) AS JODIA,
            prty_rsk_forum_cd,
            prty_rsk_lvl_crn_fnl_cd,
            prty_rsk_cla_fnl_cd,
            prty_rsk_cla_non_frcd_id,
            prty_rsk_cla_frcd_idct,
            prty_rsk_cla_ovrrd_dt,
            prty_rsk_rcm_fnl_cd,
            prty_rsk_rcm_nm,
            prty_rsk_rcm_dt,
            prty_rsk_rcm_rev_dt,
            prty_rsk_mntr_prtf_fnl_cd,
            hash(
                prty_rsk_forum_cd,
                prty_rsk_lvl_crn_fnl_cd,
                prty_rsk_cla_fnl_cd,
                prty_rsk_cla_non_frcd_id,
                prty_rsk_cla_frcd_idct,
                prty_rsk_cla_ovrrd_dt,
                prty_rsk_rcm_fnl_cd,
                prty_rsk_rcm_nm,
                prty_rsk_rcm_dt,
                prty_rsk_rcm_rev_dt,
                prty_rsk_mntr_prtf_fnl_cd
            ) AS attr_hash
        FROM enr_prty_rsk_mntr_sheet
    )
    , raw_base AS (
        SELECT
            IDENT AS ent_id,
            SUBSTRING(IDPNME, 3) AS prty_inl_id,
            ingestion_timestamp AS ctrl_start_dt,
            NULL AS ctrl_end_dt,
            deleted_flag AS del_flg,
            0 AS rej_flg,
            ingestion_timestamp AS ctrl_updt_dt,
            CONCAT(IDENT, '|', SUBSTRING(IDPNME, 3)) AS prty_id,
            CAST(JODIA AS TIMESTAMP) AS JODIA,
            CONCAT(IDENT, '|', IDFORUM) AS prty_rsk_forum_cd,
            CONCAT(IDENT, '|', IDLOCFINAL) AS prty_rsk_lvl_crn_fnl_cd,
            CONCAT(IDENT, '|', IDCLASSERISCOFINAL) AS prty_rsk_cla_fnl_cd,
            IDCLASSERISCONFORC AS prty_rsk_cla_non_frcd_id,
            INCLASSERISCOFORC AS prty_rsk_cla_frcd_idct,
            CAST(DTFORCAGEM AS TIMESTAMP) AS prty_rsk_cla_ovrrd_dt,
            CONCAT(IDENT, '|', IDRECOMENDACAOFINAL) AS prty_rsk_rcm_fnl_cd,
            LICOMPRECOMENDACAO AS prty_rsk_rcm_nm,
            CAST(DTRECOMENDACAO AS TIMESTAMP) AS prty_rsk_rcm_dt,
            CAST( CASE WHEN LEFT(DTREVISAO, 4) = '0001' THEN '1900-01-01 00:00:00' ELSE DTREVISAO END AS TIMESTAMP ) AS prty_rsk_rcm_rev_dt,
            CONCAT(IDENT, '|', IDCARTSEGUIMENTOFINAL) AS prty_rsk_mntr_prtf_fnl_cd,
            ROW_NUMBER () OVER (PARTITION BY IDENT, SUBSTRING(IDPNME, 3), JODIA ORDER BY ingestion_timestamp DESC, update_timestamp DESC) AS rnk,
            hash(
                CONCAT(IDENT, '|', IDFORUM),
                CONCAT(IDENT, '|', IDLOCFINAL),
                CONCAT(IDENT, '|', IDCLASSERISCOFINAL),
                IDCLASSERISCONFORC,
                INCLASSERISCOFORC,
                CAST(DTFORCAGEM AS TIMESTAMP),
                CONCAT(IDENT, '|', IDRECOMENDACAOFINAL),
                LICOMPRECOMENDACAO,
                CAST(DTRECOMENDACAO AS TIMESTAMP),
                CAST( CASE WHEN LEFT(DTREVISAO, 4) = '0001' THEN '1900-01-01 00:00:00' ELSE DTREVISAO END AS TIMESTAMP ),
                CONCAT(IDENT, '|', IDCARTSEGUIMENTOFINAL)
            ) AS attr_hash
        FROM raw_ORA_AMRD_OUT_PES_H_DIF
        WHERE ingestion_timestamp >  TO_TIMESTAMP('{ck_ts}')
            AND ingestion_timestamp <= TO_TIMESTAMP('{up_ts}')
    )
    , base_all AS (
        SELECT * FROM historical
        UNION ALL
        SELECT ent_id,prty_inl_id,ctrl_start_dt,ctrl_end_dt,del_flg,rej_flg,ctrl_updt_dt,prty_id,JODIA,prty_rsk_forum_cd,prty_rsk_lvl_crn_fnl_cd,prty_rsk_cla_fnl_cd,prty_rsk_cla_non_frcd_id,prty_rsk_cla_frcd_idct,prty_rsk_cla_ovrrd_dt,prty_rsk_rcm_fnl_cd,prty_rsk_rcm_nm,prty_rsk_rcm_dt,prty_rsk_rcm_rev_dt,prty_rsk_mntr_prtf_fnl_cd,attr_hash
        FROM raw_base WHERE rnk = 1
    )
    , changes AS (
        SELECT *,
            LAG(attr_hash) OVER ( PARTITION BY ent_id, prty_inl_id ORDER BY JODIA ) AS prev_hash
        FROM base_all
    )
    , flagged AS (
        SELECT *,
            CASE
                WHEN prev_hash IS NULL THEN 1
                WHEN attr_hash <> prev_hash THEN 1
                ELSE 0
            END AS change_detected
        FROM changes
    )
    , versioned AS (
        SELECT *,
            SUM(change_detected) OVER ( PARTITION BY ent_id, prty_inl_id ORDER BY JODIA ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW ) AS scd_version
        FROM flagged
    )
    , reprocess_cte AS (
        SELECT *
            , ROW_NUMBER() OVER ( PARTITION BY prty_id, JODIA ORDER BY ctrl_start_dt DESC ) AS rn
        FROM versioned
        WHERE change_detected = 1
    )
    SELECT
        MD5(CONCAT_WS(ent_id,del_flg,rej_flg,prty_inl_id,prty_id,prty_rsk_forum_cd,prty_rsk_lvl_crn_fnl_cd,prty_rsk_cla_fnl_cd,prty_rsk_cla_non_frcd_id,prty_rsk_cla_frcd_idct,prty_rsk_cla_ovrrd_dt,prty_rsk_rcm_fnl_cd,prty_rsk_rcm_nm,prty_rsk_rcm_dt,prty_rsk_rcm_rev_dt,prty_rsk_mntr_prtf_fnl_cd,JODIA)) as sk_enr_prty_rsk_mntr_sheet,
        ctrl_start_dt,
        NULL AS ctrl_end_dt,
        JODIA AS ref_start_dt,
        LEAD(JODIA) OVER ( PARTITION BY ent_id, prty_inl_id ORDER BY JODIA ) AS ref_end_dt,
        CASE WHEN LEAD(JODIA) OVER ( PARTITION BY ent_id, prty_inl_id ORDER BY JODIA ) IS NULL THEN 1 ELSE 0 END AS ctrl_state,
        ctrl_updt_dt,
        JODIA AS ref_last_dt,
        ent_id,
        del_flg,
        rej_flg,
        prty_id,
        prty_inl_id,
        prty_rsk_forum_cd,
        prty_rsk_lvl_crn_fnl_cd,
        prty_rsk_cla_fnl_cd,
        prty_rsk_cla_non_frcd_id,
        prty_rsk_cla_frcd_idct,
        prty_rsk_cla_ovrrd_dt,
        prty_rsk_rcm_fnl_cd,
        prty_rsk_rcm_nm,
        prty_rsk_rcm_dt,
        prty_rsk_rcm_rev_dt,
        prty_rsk_mntr_prtf_fnl_cd
    FROM reprocess_cte
    WHERE rn = 1
    """)
    #---------------------------------------------MERGE--------------------------------------------------------
    spark.sql("""
    MERGE INTO enr_prty_rsk_mntr_sheet tgt
    USING scd2_result src
    ON  tgt.ent_id = src.ent_id
    AND tgt.prty_inl_id = src.prty_inl_id
    AND tgt.ref_start_dt = src.ref_start_dt

    WHEN MATCHED THEN
    UPDATE SET *

    WHEN NOT MATCHED THEN
    INSERT *
    """)
    #---------------------------------------------NEW_DATA--------------------------------------------------------
    spark.sql("""---new_data
    CREATE OR REPLACE TEMP VIEW scd2_corrected AS
    WITH CTE0 AS (
        SELECT
            LEAD(ref_start_dt) OVER ( PARTITION BY ent_id, prty_inl_id ORDER BY ref_start_dt ) AS ref_validation,
            CASE WHEN LEAD(ref_start_dt) OVER ( PARTITION BY ent_id, prty_inl_id ORDER BY ctrl_start_dt ) <> ref_end_dt THEN 1 ELSE 0 END AS validation_case,
            *
        FROM enr_prty_rsk_mntr_sheet
    )
    , CTE2 AS (
        SELECT
            CASE WHEN validation_case = 1
                THEN ROW_NUMBER() OVER ( PARTITION BY ent_id, prty_inl_id, validation_case ORDER BY ref_start_dt ) ELSE 1 END AS test,
            *
        FROM CTE0
    )
    , CTE3 AS (
        SELECT
            LAG(ref_end_dt, 1, ref_start_dt) OVER ( PARTITION BY ent_id, prty_inl_id ORDER BY ref_start_dt ) AS lag_validation,
            *
        FROM CTE2
        WHERE test = 1
        ORDER BY ref_start_dt DESC
    )
    SELECT
        sk_enr_prty_rsk_mntr_sheet,
        ctrl_start_dt,
        ctrl_end_dt,
        ref_start_dt,
        ref_end_dt,
        ctrl_state,
        ctrl_updt_dt,
        ref_last_dt,
        ent_id,
        del_flg,
        rej_flg,
        prty_id,
        prty_inl_id,
        prty_rsk_forum_cd,
        prty_rsk_lvl_crn_fnl_cd,
        prty_rsk_cla_fnl_cd,
        prty_rsk_cla_non_frcd_id,
        prty_rsk_cla_frcd_idct,
        prty_rsk_cla_ovrrd_dt,
        prty_rsk_rcm_fnl_cd,
        prty_rsk_rcm_nm,
        prty_rsk_rcm_dt,
        prty_rsk_rcm_rev_dt,
        prty_rsk_mntr_prtf_fnl_cd 
    FROM CTE3
    WHERE lag_validation = ref_start_dt
    ORDER BY prty_id, ref_start_dt DESC
    """)
    #---------------------------------------------OVERWRITE--------------------------------------------------------
    spark.table("scd2_corrected") \
        .write \
        .mode("overwrite") \
        .saveAsTable("enr_prty_rsk_mntr_sheet_bkp")

    spark.table("enr_prty_rsk_mntr_sheet_bkp") \
        .write \
        .mode("overwrite") \
        .saveAsTable("enr_prty_rsk_mntr_sheet")

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# MARKDOWN ********************

# #### Update checkpoint and insert checkpoint from CI - Finish Loop

# CELL ********************

max_iterations = 100
iteration = 0

while iteration < max_iterations:

    ck_ts = None
    up_ts = None

    try:

        iteration += 1

        print(f"Iteração {iteration} de {max_iterations}")

        ck_ts, up_ts = get_next_batch(process_checkpoint)

        print(f"Checkpoint: {ck_ts}")
        print(f"Upper timestamp: {up_ts}")

        if up_ts == "1900-01-01 00:00:00":

            print("Não existem novos dados para processar.")
            engine.send_finish_notification()
            break

        process_batch(ck_ts, up_ts)

        print(f"A atualizar checkpoint para {up_ts}")

        medallion_framework.update_process_checkpoint(
            process_name=process_checkpoint,
            process_end_date=up_ts
        )

        print(f"Batch concluído até {up_ts}")

    except Exception as e:

        print(
            f"Erro na iteração {iteration}. "
            f"Checkpoint={ck_ts}, UpTS={up_ts}"
        )

        engine.send_finish_notification()

        raise

else:

    raise Exception(
        f"Número máximo de iterações ({max_iterations}) atingido."
    )

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }
