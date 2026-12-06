# Monitoring Evidence and Handover

## Locally completed
- [x] Application telemetry instrumentation and regression tests in the application repository.
- [x] Log Analytics Workspace and Application Insights Terraform configuration.
- [x] Storage diagnostic settings.
- [x] API 5xx alert rule.
- [x] API latency alert rule.
- [x] Application exceptions alert rule.
- [x] Azure Portal monitoring dashboard Terraform configuration.
- [x] Monitoring and network documentation.
- [x] Editable network architecture diagram source.

## Live verification — deployment owner: Fahad
- [ ] Confirm monitoring resources exist in the production resource group.
- [ ] Confirm AppRequests and AppExceptions are arriving in Log Analytics.
- [ ] Confirm storage diagnostic categories and logs.
- [ ] Confirm all three alert rules are enabled.
- [ ] Confirm Action Group recipients and perform a notification test.
- [ ] Open the Azure Portal dashboard and verify that tiles render with real telemetry.
- [ ] Capture timestamped screenshots of the deployed resources and dashboard.
- [ ] Validate the network diagram against the deployed VNet, subnets and NSGs.
- [ ] Export the verified network diagram to PNG or SVG.
- [ ] Configure availability monitoring after the application endpoint is available.

## Important
Terraform validation is local configuration validation only. It does not prove that resources have been deployed or that alerts and notifications work. No shared Terraform state or Azure deployment was performed by this contributor.
