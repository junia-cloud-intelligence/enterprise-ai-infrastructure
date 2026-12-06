# Observability Implementation

## 1. Overview

This document records the application telemetry, infrastructure monitoring configuration, storage diagnostics, testing evidence, and outstanding validation tasks for the Enterprise Intelligence Hub project.

**Responsible contributor:** Carol
**Area:** Infrastructure Monitoring, Observability and Network Architecture

## 2. Application Telemetry

Application telemetry was implemented in the application repository.

Implemented components:
- Conditional Azure Monitor OpenTelemetry configuration.
- FastAPI application monitoring initialization.
- Distributed tracing for RAG orchestration.
- Instrumentation of routing, SQL, document retrieval and answer generation.
- ETL pipeline execution tracing.
- Exception recording using error classification without recording exception messages.

Telemetry requires a valid Application Insights connection string to be enabled.

**Application implementation:** Merged through application PR #3.

## 3. Infrastructure Monitoring

The infrastructure Terraform configuration introduces:

### Log Analytics Workspace
- Resource: `azurerm_log_analytics_workspace`
- SKU: PerGB2018
- Retention: 30 days
- Daily ingestion quota: 0.5 GB

### Application Insights
- Resource: `azurerm_application_insights`
- Application type: Web
- Workspace-based configuration linked to Log Analytics.

These resources are defined in `terraform/monitoring.tf`.

## 4. Azure Monitor Action Group

A team Action Group is defined in Terraform.

Configured email receivers:
- Fahad: fahad.farrukh@student.junia.com
- Ali: ali.alaffi@student.junia.com
- Carol: carol-jeffri.j-antony-jayaraj@student.junia.com

The Action Group is intended to distribute monitoring alert notifications to the three project members.

**Status:** Terraform configuration prepared. Azure creation and email receiver verification are pending.

## 5. Storage Diagnostics

Blob Storage diagnostic settings are defined in `terraform/diagnostics.tf`.

Configured log categories:
- StorageRead
- StorageWrite
- StorageDelete

Configured metric categories:
- Transaction
- Capacity

Logs and metrics are directed to the Log Analytics Workspace.

**Status:** Terraform configuration prepared. Live Azure diagnostic data is not yet verified.

## 6. Testing and Validation Evidence

### Application tests
- Full regression test suite: 30 passed.
- One warning reported during testing.
- Security and operational regression tests included.

### Terraform validation
- Terraform formatting check completed.
- Terraform validation successful.
- Git diff whitespace check passed.
- GitHub Terraform CI check passed.

These checks validate the local configuration and automated CI pipeline. They do not establish that Azure resources have been deployed.

## 7. Pull Request Status

### Application repository
- Application telemetry implementation merged through PR #3.

### Infrastructure repository
- Branch: `feat/carol-observability`
- Commit: `db08820`
- Pull request: #5
- Includes `terraform/monitoring.tf` and `terraform/diagnostics.tf`.
- Terraform CI validation passed.
- Required reviewer approval is pending.

## 8. Outstanding Work

The following activities remain:

1. Obtain infrastructure PR review and approval.
2. Coordinate deployment with the authorized project owner.
3. Verify Log Analytics Workspace and Application Insights in Azure.
4. Verify Action Group creation and email receiver confirmation.
5. Implement and validate API availability alerts.
6. Implement and validate HTTP 5xx error-rate alerts.
7. Implement and validate API latency alerts.
8. Prepare an Azure Workbook showing requests, errors, latency and ETL outcomes.
9. Verify live application telemetry and storage diagnostic data.
10. Capture screenshots of the deployed monitoring configuration and update the project delivery report.

## 9. Deployment and Security Notes

No production Azure deployment was performed as part of this implementation work.

Shared production infrastructure, secrets and Terraform state must only be accessed or modified through the authorized project deployment process.

The monitoring configuration remains subject to project review and deployment validation.

## 10. Additional Alert Configuration

Two Azure Monitor scheduled query alert definitions have been prepared locally:

- API HTTP 5xx error-rate alert: threshold above 5%, with at least 20 requests over 10 minutes.
- API response latency alert: p95 latency above 2,000 ms, with at least 20 requests over 15 minutes.

Both alert definitions reference the Log Analytics Workspace and team Action Group.

Terraform validation succeeded locally. These alert rules have not been deployed or tested against live telemetry.

API availability monitoring remains pending because no deployed App Service or Container App public endpoint was found during verification.

## 11. Current Deployment Status

Infrastructure PR #5 has been merged into main.

The monitoring resources have not yet been confirmed in Azure. Shared production deployment is being handled by the authorized infrastructure owner.

The alert configurations are being prepared independently on branch feat/carol-monitoring-alerts.
