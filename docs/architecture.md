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
      ST["Storage account<br/>QRadar checkpoints"]
      LH["Azure Lighthouse delegation<br/>to External ID tenant"]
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
  QR -- "checkpoints" --> ST
  LH -. "authorizes" .-> DIAG
```

## Deployment flow

```mermaid
flowchart TD
  A["1. main.bicep<br/>Management: Log Analytics, Event Hub, storage<br/>Identity: External ID tenant"]
  A --> B["2. lighthouse.bicep (workforce tenant)<br/>delegate logging RG to External ID tenant"]
  B --> C["3. diagnostics.bicep (External ID tenant)<br/>send logs to workspace"]
  C --> D["4. main.bicep, enableDataExport=true<br/>after logs arrive"]
```

## Prerequisites

| Step | Required access |
| --- | --- |
| 1 | Contributor on both subscriptions; `Microsoft.AzureActiveDirectory`, `Microsoft.OperationalInsights`, `Microsoft.EventHub`, `Microsoft.Storage` providers registered |
| 2 | Owner on the Management subscription; `Microsoft.ManagedServices` registered; a group in the External ID tenant with Security Administrator |
| 3 | Member of that group, plus temporary Contributor at root scope `/` in the External ID tenant (see the header of `diagnostics.bicep`) |
| 4 | Same as step 1. Every table in `exportTables` must already exist in the workspace; remove any your tenant does not emit |

Commands are in each file's header. If step 3 is blocked, configure the diagnostic setting in the Entra admin center ([Microsoft guide](https://learn.microsoft.com/en-us/entra/external-id/customers/how-to-azure-monitor)).

## QRadar log source

Use the Microsoft Azure Event Hubs protocol with the `qradar-listen` connection string, consumer group `qradar`, and the checkpoint storage account's connection string. Retrieve both from Azure; do not commit them.

## Assumptions

- Each subscription is targeted with its own deployment scope; the diagnostic setting is a tenant-level resource in the External ID tenant and needs an admin there plus `Log Analytics Contributor` on the workspace.
- The External ID tenant is a separate Entra tenant with no subscription of its own, so **Azure Lighthouse** delegates the logging resource group to it.
- Log Analytics is the primary log store; Event Hub is fed via workspace data export so QRadar reads from one governed pipeline. (Alternative: add a direct diagnostic destination to Event Hub.)
- Power Pages, app registrations and user flows are configured outside Bicep (Microsoft Graph).

## Layout

```
infra/external-id/
  main.bicep
  lighthouse.bicep
  diagnostics.bicep
  modules/
  parameters/main.bicepparam
```

This is deployed with Azure CLI, separately from the `azd` upload infrastructure in `infra/`.
