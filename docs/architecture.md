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
  A["1. azd provision: main.bicep<br/>Management: Log Analytics, Event Hub, storage<br/>Identity: External ID tenant"]
  A --> B["2. lighthouse.bicep (workforce tenant)<br/>delegate logging RG to External ID tenant"]
  B --> C["3. diagnostics.bicep (External ID tenant)<br/>send logs to workspace"]
  C --> D["4. azd provision, ENABLE_DATA_EXPORT=true<br/>after logs arrive"]
```

## Prerequisites

| Step | Required access |
| --- | --- |
| 1 | Contributor on both subscriptions; `Microsoft.AzureActiveDirectory`, `Microsoft.OperationalInsights`, `Microsoft.EventHub`, `Microsoft.Storage` providers registered |
| 2 | Owner on the Management subscription; `Microsoft.ManagedServices` registered; a group in the External ID tenant with Security Administrator |
| 3 | Member of that group, plus temporary Contributor at root scope `/` in the External ID tenant (see the header of `diagnostics.bicep`) |
| 4 | Same as step 1. Every table in `exportTables` must already exist in the workspace; remove any your tenant does not emit |

## Provisioning with azd

This is a separate azd project from the uploads project at the repository root.
The [sample environment file](../infra/external-id/sample.env) lists the required
settings. It is a reference and is not loaded automatically by azd; configure
the values with `azd env set` as shown below.
From PowerShell, initialize it and set the required values (replace the example
values before running):

```powershell
Set-Location infra\external-id
azd auth login
azd env new external-id-dev
azd env set AZURE_SUBSCRIPTION_ID "<management-subscription-id>"
azd env set AZURE_LOCATION "canadaeast"
azd env set IDENTITY_SUBSCRIPTION_ID "<identity-subscription-id>"
azd env set WORKSPACE_NAME "<log-analytics-workspace-name>"
azd env set EVENT_HUB_NAMESPACE_NAME "<globally-unique-event-hub-namespace>"
azd env set TENANT_DOMAIN_PREFIX "<available-tenant-domain-prefix>"
azd env set TENANT_DISPLAY_NAME "Portal Customers"
azd provision
```

Both subscriptions must be accessible from the workforce tenant. The selected
management subscription is the deployment scope; the identity subscription is
targeted by a nested deployment. Set `AZURE_LOCATION` to `canadaeast` so azd's
deployment location and the resource location match; the parameter file also
defaults to `canadaeast` when that variable is absent. Review the [prerequisites](#prerequisites)
and expected Azure charges before provisioning. The tenant data location
defaults to `United States`, and its country code defaults to `CA`. Tenant data
location is separate from the Azure resource region and cannot be set to
`canadaeast` in this template. Canada East resources do not guarantee that
tenant identity data remains in Canada; review
[Microsoft's data residency guidance](https://learn.microsoft.com/en-us/entra/fundamentals/data-residency).
Set `TENANT_DATA_LOCATION` and `TENANT_COUNTRY_CODE` with `azd env set` if needed.
Optional `IDENTITY_RESOURCE_GROUP_NAME`, `MANAGEMENT_RESOURCE_GROUP_NAME`, and
`EVENT_HUB_NAME` override the names in `main.bicep`.

The default resource group names are fixed, not derived from the azd environment.
Choose distinct names and other globally unique resource names for separate
deployments; different azd environments alone do not isolate resources.

After provisioning, use `azd env get-values` to find the deployment outputs.
Run `lighthouse.bicep` from the workforce tenant and `diagnostics.bicep` from
the External ID tenant as described in their headers. These steps are not run
automatically by azd. If diagnostics deployment is blocked, configure it in
the Entra admin center ([Microsoft guide](https://learn.microsoft.com/en-us/entra/external-id/customers/how-to-azure-monitor)).
Sign back in to the workforce tenant for azd provisioning if needed.

Once the required log tables exist, enable export and provision again:

```powershell
azd env set ENABLE_DATA_EXPORT true
azd provision
```

The export remains enabled for subsequent provisions while that environment
value is `true`. If the tenant does not emit every table listed in
`modules/logging.bicep`, remove the unavailable tables before enabling export.
App registrations, user flows, and Power Pages configuration remain separate.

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
  azure.yaml
  main.bicep
  main.bicepparam
  lighthouse.bicep
  diagnostics.bicep
  modules/
  parameters/main.bicepparam
```

The original Azure CLI parameter file remains available for a direct deployment.
