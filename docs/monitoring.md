# Monitoring and Observability Report

## 1. Overview

The Enterprise Intelligence Hub uses Azure Monitor, Log Analytics and Application Insights to monitor application activity and infrastructure.

## 2. Monitoring Infrastructure

- Log Analytics Workspace: PerGB2018 SKU
- Retention: 30 days
- Daily ingestion quota: 0.5 GB
- Application Insights: workspace-based
- Storage diagnostics: Blob read, write and delete operations, transaction and capacity metrics.

## 3. Application Telemetry

The application includes Azure Monitor OpenTelemetry integration, FastAPI monitoring initialization, RAG orchestration tracing and ETL execution tracing.

Telemetry is enabled when a valid Application Insights connection string is configured.

## 4. Alert Rules

Three scheduled query alerts are configured:

| Alert | Condition |
|---|---|
| HTTP 5xx | Error rate above 5%, minimum 20 requests |
| API latency | P95 latency above 2,000 ms, minimum 20 requests |
| Application exceptions | At least one exception recorded |

All three reference the team Action Group.

## 5. Dashboard Queries

The accompanying monitoring-dashboard-queries.md contains KQL templates for request volume, HTTP errors, latency and ETL activity.

## 6. Validation

Application regression tests: 30 passed, one warning.
Terraform validation: successful.
GitHub CI: passed for the merged infrastructure changes.

Live telemetry ingestion, alert firing and notification delivery remain pending authorized deployment and verification.

## 7. Limitations and Handoff

The monitoring resources and alerts are Terraform configuration, not proof of deployed resources. The authorized infrastructure owner must deploy and verify them.

API availability monitoring remains a separate follow-up after the public application endpoint is available.
