# Notebook Framework Configuration

Configuration files for the Platform Automation Processing notebook framework.

## Files

### `worker_global_configuration.yaml.tftpl`
Terraform template for worker configuration. Contains parameterized settings that are populated during deployment:
- **Key Vault**: Secrets management configuration
- **Monitoring**: Log Analytics workspace integration
- **Data Governance**: Microsoft Purview/Fabric governance settings

**Usage**: This file is processed by Terraform and the rendered version is deployed to the implementation repository.

### `worker_global_configuration.example.yaml`
Example configuration showing expected structure and values. Use this as reference when updating the template.

**[TO CONFIRM]** Values to parameterize per environment:
- Key Vault URLs (dev, int, qua, prd)
- Log Analytics workspace IDs
- Service Principal configurations
- Environment-specific table names

### `framework_settings.ini`
General framework settings including:
- **Execution**: Timeouts, retries, parallelism
- **Logging**: Log levels, file paths, formats
- **Storage**: Lakehouse paths (temp, archive, config)
- **Monitoring**: Metrics collection, Application Insights
- **Data Governance**: Purview integration, lineage tracking
- **Spark**: Executor memory, cores, partitions

### `custom_monitoring_analytics.ini`
Monitoring-specific configuration for Log Analytics integration.

## Integration with Notebooks

Notebooks reference these configurations:

```python
# In GLB_FET_NB_Helper_v001 or processing notebooks
config = load_configuration(
    lakehouse_name="GLB_FET_LH_PlatformProcessing",
    config_path="Files/config/worker_global_configuration.yaml"
)
```

## Deployment

Configurations are deployed via:
1. **Terraform**: Renders `.tftpl` templates with environment-specific values
2. **Azure DevOps**: Scaffold files copied to implementation repository
3. **Fabric Git Sync**: Synced to workspace lakehouse Files folder

## Key Vault Secrets Required

The following secrets must exist in the configured Key Vault:
- `log-analytics-workspace-id`
- `log-analytics-primary-key`
- `tenant-id`
- `sp-purview-fabric-client-id`
- `sp-purview-fabric-client-secret`
- `sp-purview-fabric-client-name`

Coordinate with **DSI** and **Jennifer** for Key Vault access and secret provisioning.
