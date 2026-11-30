# Fabric notebook source - Helper functions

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

# # Helper Notebook - Global Utilities
#
# This notebook provides reusable helper functions for the Platform Automation Processing framework.
# Version: v001

# CELL ********************

from pyspark.sql import SparkSession, DataFrame
from pyspark.sql import functions as F
from typing import Dict, List, Optional
import logging

# Initialize Spark session
spark = SparkSession.builder.getOrCreate()

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# MARKDOWN ********************

# ## Configuration Management Functions

# CELL ********************

def load_configuration(lakehouse_name: str, config_path: str) -> Dict:
    """
    Load configuration from YAML file stored in lakehouse.

    Args:
        lakehouse_name: Name of the lakehouse containing config
        config_path: Path to configuration YAML file

    Returns:
        Dictionary with configuration parameters
    """
    import yaml

    logger.info(f"Loading configuration from {lakehouse_name}/{config_path}")

    # [TO CONFIRM] Implementation depends on lakehouse file access patterns
    # Placeholder for configuration loading logic
    config = {
        "version": "1.0.0",
        "environment": "FET",
        "settings": {}
    }

    return config

# MARKDOWN ********************

# ## Data Quality Functions

# CELL ********************

def validate_dataframe_schema(df: DataFrame, expected_columns: List[str]) -> bool:
    """
    Validate that DataFrame contains expected columns.

    Args:
        df: Spark DataFrame to validate
        expected_columns: List of expected column names

    Returns:
        True if schema is valid, False otherwise
    """
    actual_columns = set(df.columns)
    expected_columns_set = set(expected_columns)

    missing_columns = expected_columns_set - actual_columns

    if missing_columns:
        logger.error(f"Missing columns: {missing_columns}")
        return False

    logger.info("Schema validation passed")
    return True

def add_audit_columns(df: DataFrame) -> DataFrame:
    """
    Add standard audit columns to DataFrame.

    Args:
        df: Source DataFrame

    Returns:
        DataFrame with audit columns added
    """
    from datetime import datetime

    return df.withColumn("_audit_timestamp", F.lit(datetime.utcnow())) \
             .withColumn("_audit_source", F.lit("platform_processing"))

# MARKDOWN ********************

# ## Lakehouse Utility Functions

# CELL ********************

def write_to_lakehouse(
    df: DataFrame,
    lakehouse_name: str,
    table_name: str,
    mode: str = "append",
    partition_by: Optional[List[str]] = None
) -> None:
    """
    Write DataFrame to lakehouse table with standard patterns.

    Args:
        df: DataFrame to write
        lakehouse_name: Target lakehouse name
        table_name: Target table name
        mode: Write mode (append, overwrite)
        partition_by: Optional list of partition columns
    """
    logger.info(f"Writing to {lakehouse_name}.{table_name} in {mode} mode")

    writer = df.write.format("delta").mode(mode)

    if partition_by:
        writer = writer.partitionBy(*partition_by)

    # [TO CONFIRM] Adjust path pattern based on actual lakehouse structure
    writer.saveAsTable(f"{lakehouse_name}.{table_name}")

    logger.info(f"Successfully wrote {df.count()} rows")

# MARKDOWN ********************

# ## Monitoring and Logging Functions

# CELL ********************

def log_execution_metrics(
    notebook_name: str,
    execution_time: float,
    rows_processed: int,
    status: str = "SUCCESS"
) -> None:
    """
    Log execution metrics for monitoring.

    Args:
        notebook_name: Name of the executing notebook
        execution_time: Execution time in seconds
        rows_processed: Number of rows processed
        status: Execution status (SUCCESS, FAILED)
    """
    metrics = {
        "notebook": notebook_name,
        "execution_time_seconds": execution_time,
        "rows_processed": rows_processed,
        "status": status
    }

    logger.info(f"Execution metrics: {metrics}")

    # [TO CONFIRM] Integration with monitoring system (e.g., Application Insights)
    # Placeholder for metrics export

# MARKDOWN ********************

# ## Helper Initialization

# CELL ********************

logger.info("Helper notebook v001 loaded successfully")
logger.info(f"Spark version: {spark.version}")

# METADATA ********************

# META {
# META   "language": "python",
# META   "language_group": "synapse_pyspark"
# META }
