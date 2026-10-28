# Fabric notebook source

# METADATA ********************

# META {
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
# META     "environment": {}
# META   }
# META }

# CELL ********************




# NOTES:

# Notebook used to Help in CICD Operation

#imports
import logging
from notebookutils import mssparkutils
import json
import base64
import os

yamls_source_container =""
yamls_source_storage_account =""
yamls_source_path =""
#yamls_dictionary_list = None

#initializations
# Create a custom logger
logger = logging.getLogger(__name__)
# Set the log level (DEBUG, INFO, WARNING, ERROR, CRITICAL)
logger.setLevel(logging.DEBUG)


# Copy YAML To Lakehouse


def copy_yamls_to_lakehouse_from_storage_account(source_container,source_storage_account,source_path, recursive=True):

    # Copy yamls from Azure Storage Account o Lakehouse

    workspace_id =mssparkutils.runtime.context.get("currentWorkspaceId")
    lakehouse_id = mssparkutils.runtime.context.get("defaultLakehouseId")
    # Copy data from source to destination
    source_path = f"abfss://{source_container}@{source_storage_account}.dfs.core.windows.net/{source_path}"
    destination_path = "abfss://{workspace_id}@onelake.dfs.fabric.microsoft.com/{lakehouse_id}/Files/Wheels-Testing"
    
    # Perform the copy operation
    mssparkutils.fs.cp(source_path, destination_path, recurse=recursive)

def copy_yamls_to_lakehouse_from_cicd(yamls_dictionary_list,output_directory="Files"):

    # Copy yamls from CICD

    workspace_id = spark.conf.get("trident.workspace.id")
    lakehouse_id = spark.conf.get("trident.lakehouse.id")
    destination_path = f"abfss://{workspace_id}@onelake.dfs.fabric.microsoft.com/{lakehouse_id}/{output_directory}"
    notebookutils.fs.mkdirs(destination_path)
    file_dict_array = json.loads(yamls_dictionary_list)
    for file_dict in file_dict_array:
        file_normalized_name = file_dict['file_name'].replace("\\", '/')
        file_path = f"{destination_path}/{file_normalized_name}"
        #decode file content
        directory = os.path.dirname(file_path)
        print(directory)
        if(not notebookutils.fs.exists(directory)):
            notebookutils.fs.mkdirs(directory)
        decoded_bytes = base64.b64decode(file_dict["file_content"].encode('utf-8'))
        file_content = decoded_bytes.decode('utf-8')
        notebookutils.fs.put(file_path,file_content,overwrite=True)

if(yamls_source_container != ""):
    logger.debug("Executing: copy_yamls_to_lakehouse")
    copy_yamls_to_lakehouse_from_storage_account(yamls_source_container,yamls_source_storage_account,yamls_source_path, recursive=True)
    logger.debug("Done: copy_yamls_to_lakehouse")
else:
    logger.debug("Skipped: copy_yamls_to_lakehouse")

if(yamls_dictionary_list is not None):
    logger.debug("Executing: copy_yamls_to_lakehouse_from_cicd")
    copy_yamls_to_lakehouse_from_cicd(yamls_dictionary_list)
    logger.debug("Done: copy_yamls_to_lakehouse_from_cicd")
else:
    logger.debug("Skipped: copy_yamls_to_lakehouse_from_cicd")

         

        
