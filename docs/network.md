# Network Architecture Report

## 1. Overview

The Enterprise Intelligence Hub network is defined using Azure Virtual Network, subnets, service endpoints and Network Security Groups.

## 2. Network Addressing

| Component | Configuration |
|---|---|
| Virtual Network | 10.0.0.0/16 |
| Application subnet | 10.0.1.0/24 |
| Data subnet | 10.0.2.0/24 |
| Application subnet delegation | Microsoft.App/environments |

The CIDRs correspond to the current project network design and should be checked against deployed Azure resources.

## 3. Application Subnet

The application subnet includes service endpoints for:
- Microsoft.Storage
- Microsoft.Sql
- Microsoft.KeyVault

It is delegated to Azure Container Apps environments.

## 4. Network Security

The application NSG defines:
- Internal application subnet traffic.
- Azure Load Balancer probe traffic.
- HTTPS outbound traffic.
- Azure DNS access.
- SQL connectivity.
- Deny rules for other inbound and outbound traffic.

The data NSG permits application-subnet traffic on TCP ports 443 and 1433 and denies other inbound traffic.

## 5. Expected Traffic Flow

Browser -> Managed HTTPS ingress -> Application workload -> SQL database or document retrieval services.

The backend and ETL workload communicate with approved Azure services and external AI services over HTTPS where configured.

## 6. Security and Limitations

The data subnet is reserved for data connectivity. The current configuration does not establish that private endpoints have been deployed.

Container Apps ingress is managed separately from subnet NSG ingress.

Network rules and platform egress requirements must be verified during deployment.

## 7. Deployment Status

This report describes the Terraform-defined network architecture. Live connectivity and deployed NSG behavior require verification by the authorized infrastructure owner.
