# Entra External ID for Power Pages – Architecture

Two-subscription layout: **Identity** (External ID tenant resource) and **Management** (logging and SIEM integration).

```mermaid
flowchart LR
  subgraph EXT["Entra External ID (CIAM) tenant"]
    TEN["Microsoft.AzureActiveDirectory/ciamDirectories<br/>External ID tenant"]
    APP["App registration / user flows<br/>(configured post-deploy via Graph)"]
    DIAG["Tenant diagnostic setting<br/>Microsoft.aadiam/diagnosticSettings<br/>all log categories"]
  end

  subgraph IDSUB["Subscription: Identity"]
    RGI["rg-identity<br/>(holds the ciamDirectories resource)"]
  end

  subgraph MGMT["Subscription: Management"]
    subgraph RGM["rg-management-logging"]
      LAW["Log Analytics workspace<br/>(all External ID logs)"]
      EXPORT["Workspace data export rule<br/>SigninLogs, AuditLogs, ..."]
      subgraph EHNS["Event Hub namespace"]
        EH["Event Hub: qradar-entra-logs<br/>consumer group: qradar"]
      end
    end
  end

  PP["Power Pages site<br/>(Dataverse environment)"]
  QR["IBM QRadar"]

  TEN --- RGI
  PP -- "OIDC sign-in" --> TEN
  APP --- TEN
  TEN --> DIAG
  DIAG -- "1. all logs" --> LAW
  LAW --> EXPORT
  EXPORT -- "2. forward" --> EH
  QR -- "pulls" --> EH
```

## Deployment flow

```mermaid
flowchart TD
  M["main.bicep (orchestration)"]
  M --> A["1. Management sub: logging.bicep<br/>RG, Log Analytics, Event Hub ns + hub, data export"]
  M --> B["2. Identity sub: identity.bicep<br/>RG, External ID tenant (ciamDirectories)"]
  A --> C["3. Tenant scope: diagnostics.bicep<br/>aadiam diagnostic setting -> workspace ID"]
  B --> C
```

## Assumptions

- Each subscription is targeted with its own deployment scope; the diagnostic setting is a tenant-level resource in the External ID tenant and needs an admin there plus `Log Analytics Contributor` on the workspace.
- The External ID tenant is a separate Entra tenant, so sending its logs to a workspace in the Management subscription typically requires **Azure Lighthouse** (or the Management subscription being associated with that tenant).
- Log Analytics is the primary log store; Event Hub is fed via workspace data export so QRadar reads from one governed pipeline. (Alternative: add a direct diagnostic destination to Event Hub.)
- Power Pages, app registrations and user flows are configured outside Bicep (Microsoft Graph).

## Proposed layout

```
infra/
  main.bicep
  modules/logging.bicep
  modules/identity.bicep
  modules/diagnostics.bicep
  parameters/*.bicepparam
```
