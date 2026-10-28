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

# CELL ********************

from workerFactory import workerfactory
import medallion_framework

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# CELL ********************

medallion_framework.setup_lakehouse()

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# CELL ********************


# ============================================================
#   enr_prty_rsk_mntr_sheet (SCD22)
# ============================================================

table_name = "enr_prty_rsk_mntr_sheet"

columns_list = [
    {"name": "ent_id",                    "data_type": "STRING NOT NULL"},
    {"name": "del_flg",                   "data_type": "INT"},
    {"name": "rej_flg",                   "data_type": "INT"},
    {"name": "prty_id",                   "data_type": "STRING NOT NULL"},
    {"name": "prty_inl_id",               "data_type": "STRING NOT NULL"},
    {"name": "prty_rsk_forum_cd",         "data_type": "STRING"},
    {"name": "prty_rsk_lvl_crn_fnl_cd",   "data_type": "STRING"},
    {"name": "prty_rsk_cla_fnl_cd",       "data_type": "STRING"},
    {"name": "prty_rsk_cla_non_frcd_id",  "data_type": "STRING"},
    {"name": "prty_rsk_cla_frcd_idct",    "data_type": "STRING"},
    {"name": "prty_rsk_cla_ovrrd_dt",     "data_type": "TIMESTAMP"},
    {"name": "prty_rsk_rcm_fnl_cd",       "data_type": "STRING"},
    {"name": "prty_rsk_rcm_nm",           "data_type": "STRING"},
    {"name": "prty_rsk_rcm_dt",           "data_type": "TIMESTAMP"},
    {"name": "prty_rsk_rcm_rev_dt",       "data_type": "TIMESTAMP"},
    {"name": "prty_rsk_mntr_prtf_fnl_cd", "data_type": "STRING"},

]

try:
    medallion_framework.create_table_with_control_SCD22(table_name, columns_list, drop_if_exists=False, partition_cols=["ent_id"])
except Exception as e:
    if "TABLE_OR_VIEW_ALREADY_EXISTS" in str(e):
        print("Table already exists. Skipping.")
    else:
        raise

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# CELL ********************

# ============================================================
#   enr_prty_rsk_mntr_rqst (SCD2)
# ============================================================

table_name = "enr_prty_rsk_mntr_rqst"

columns_list = [
    {"name": "ent_id",                         "data_type": "STRING NOT NULL"},
    {"name": "del_flg",                        "data_type": "INT"},
    {"name": "rej_flg",                        "data_type": "INT"},
    {"name": "prty_rsk_mntr_rqst_id",          "data_type": "STRING NOT NULL"},
    {"name": "rqst_inl_id",                    "data_type": "STRING"},
    {"name": "prty_id",                        "data_type": "STRING"},
    {"name": "prty_rsk_rqst_start_dt",         "data_type": "TIMESTAMP"},
    {"name": "prty_rsk_rqst_end_dt",           "data_type": "TIMESTAMP"},
    {"name": "prty_rsk_cla_fnl_cd",            "data_type": "STRING"},
    {"name": "prty_rsk_stts_cd",               "data_type": "STRING"},
    {"name": "prty_rsk_lvl_crn_fnl_cd",        "data_type": "STRING"},
    {"name": "prty_rsk_rcm_fnl_cd",            "data_type": "STRING"},
    {"name": "prty_rsk_mntr_prtf_fnl_cd",      "data_type": "STRING"},
    {"name": "prty_rsk_ref_id",                "data_type": "STRING"},
    {"name": "prty_rsk_assts_amnt",            "data_type": "STRING"},
    {"name": "prty_rsk_rule_cd",               "data_type": "STRING"},
    {"name": "prty_rsk_rcm_cd",                "data_type": "STRING"},
    {"name": "prty_rsk_lvl_crn_cd",            "data_type": "STRING"},
    {"name": "prty_rsk_cla_cd",                "data_type": "STRING"},
    {"name": "prty_rsk_jst_cd",                "data_type": "STRING"},
    {"name": "prty_rsk_typ_rqst_1_cd",         "data_type": "STRING"},
    {"name": "prty_rsk_typ_rqst_2_cd",         "data_type": "STRING"},
    {"name": "prty_rsk_src_id",                "data_type": "STRING"}
]

try:
    medallion_framework.create_table_with_control_SCD22(table_name, columns_list, drop_if_exists=False, partition_cols=["ent_id"])
except Exception as e:
    if "TABLE_OR_VIEW_ALREADY_EXISTS" in str(e):
        print("Table already exists. Skipping.")
    else:
        raise

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }

# CELL ********************

engine = workerfactory.WorkerFactory(spark,mssparkutils,medallion_framework,verbose=False)
engine.send_finish_notification()

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }
