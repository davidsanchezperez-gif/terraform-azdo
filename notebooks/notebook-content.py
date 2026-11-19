# Fabric notebook source

# METADATA ********************

# META {
# META   "kernel_info": {
# META     "name": "synapse_pyspark"
# META   },
# META   "dependencies": {
# META     "environment": {
# META       "environmentId": "{{ .EnvironmentID }}",
# META       "workspaceId": "{{ .WorkspaceID }}"
# META     }
# META   }
# META }

# MARKDOWN ********************

# # Data Points ingestion
# Environment smoke test for Spark runtime and project libraries.

# CELL ********************

from pyspark.sql import SparkSession
import great_expectations as gx

spark = SparkSession.builder.getOrCreate()

print(f"Spark version: {spark.version}")
print(f"Great Expectations version: {gx.__version__}")

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }
