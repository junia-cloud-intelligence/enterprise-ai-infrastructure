# Azure Monitor Dashboard Queries

These queries are intended for an Azure Monitor Workbook connected to the Enterprise Intelligence Hub Log Analytics Workspace.

Live results require deployed monitoring resources and application telemetry.

## 1. API Request Volume

    AppRequests
    | where TimeGenerated >= ago(24h)
    | summarize RequestCount = count() by bin(TimeGenerated, 1h)
    | order by TimeGenerated asc

## 2. HTTP 5xx Error Rate

    AppRequests
    | where TimeGenerated >= ago(24h)
    | summarize TotalRequests = count(), FailedRequests = countif(toint(ResultCode) >= 500) by bin(TimeGenerated, 5m)
    | extend ErrorRatePct = round(100.0 * FailedRequests / TotalRequests, 2)
    | order by TimeGenerated asc

## 3. API Response Latency

    AppRequests
    | where TimeGenerated >= ago(24h)
    | summarize P50LatencyMs = percentile(DurationMs, 50), P95LatencyMs = percentile(DurationMs, 95) by bin(TimeGenerated, 5m)
    | order by TimeGenerated asc

## 4. ETL Activity Discovery

    AppDependencies
    | where TimeGenerated >= ago(24h)
    | summarize ExecutionCount = count() by Name, Type, Success
    | order by ExecutionCount desc

This is an exploratory query. Its final dashboard design depends on the telemetry actually exported by the application.

## 5. Suggested Dashboard Panels

- API request volume — time chart
- HTTP 5xx error rate — time chart
- P50 and P95 latency — time chart
- ETL execution activity — table

## 6. Validation Status

These queries are templates and have not been tested against live workspace data. Validate table availability, column names and results after deployment.

## 7. Deployment and Ownership

**Implementation owner:** Carol

**Status:** Dashboard query templates prepared; live validation pending.

The authorized infrastructure owner will handle deployment. No production Azure resources were modified as part of this documentation work.
