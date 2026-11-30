# Orchestration

This folder contains orchestration configuration for the Platform Automation Processing framework.

## Structure

### `pipelines/`
Data pipeline orchestration definitions and configurations.

### `workflows/`
Workflow definitions for multi-step processing jobs.

### `config/`
Orchestration-specific configuration files (scheduling, dependencies, etc.).

## Usage

Orchestration configurations are consumed by the platform automation framework to coordinate:
- Data ingestion workflows
- Processing pipelines
- Quality checks and monitoring
- Cross-workspace dependencies

## Integration

- **Notebooks**: Referenced from `GLB_FET_NB_*` artifacts
- **Lakehouses**: Data sources from `GLB_<ENV>_LH_*` resources
- **Spark Environments**: Execution contexts `GLB_<ENV>_ENV_*`
- **Config Framework**: Settings from `configs/yamls/NB-framework/`
