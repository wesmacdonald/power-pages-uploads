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
  A["1. azd: Identity subscription<br/>External ID tenant"]
  A --> B["2. azd: Management subscription<br/>Log Analytics, Event Hub, storage"]
  B --> C["3. azd: Management subscription<br/>Lighthouse delegation"]
  C --> D["4. Azure CLI: External ID tenant<br/>diagnostic setting"]
  D --> E["5. Repeat stage 2: ENABLE_DATA_EXPORT=true<br/>after logs arrive"]
```

## Prerequisites

| Step | Required access |
| --- | --- |
| 1 | Contributor and permission to create an External ID tenant on the Identity subscription; `Microsoft.AzureActiveDirectory` registered |
| 2 | Contributor on the Management subscription; `Microsoft.OperationalInsights`, `Microsoft.EventHub`, and `Microsoft.Storage` registered |
| 3 | Owner on the Management subscription; `Microsoft.ManagedServices` registered; a group in the External ID tenant with Security Administrator |
| 4 | Member of that group, plus temporary Contributor at root scope `/` in the External ID tenant (see the diagnostics template header) |
| 5 | Log Analytics export-rule write permission and Event Hubs export permissions (for example, Azure Event Hubs Data Owner); `Microsoft.Insights` registered. Every table in `exportTables` must already exist in the workspace; remove any your tenant does not emit |

## Deployment

Run the stages below in order from the repository root, replacing placeholders
with actual values. Stages 1-3 are separate azd projects, each with its own
environment and `sample.env`; the samples are references and are not loaded
automatically. Stage 4 uses Azure CLI because it targets a tenant, not a
subscription. Install both [azd](https://learn.microsoft.com/en-us/azure/developer/azure-developer-cli/install-azd)
and [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli).
Review the prerequisites and expected Azure charges before provisioning.

The original `infra/external-id/.azure/` environment is left untouched; its
values are not automatically imported into these projects. Review the old
environment's `.env` file locally if you need its settings; do not share or
commit that file. If migrating an existing deployment, reuse its subscription,
resource group and resource names. Preview changes before provisioning, and do
not run `azd down` on the old or new environments as a migration step.

### 1. Identity subscription

Sign in to the workforce tenant and create the External ID tenant:

```powershell
Set-Location infra\external-id\01-identity
azd auth login --tenant-id "<workforce-tenant-id>"
azd env new external-id-identity
azd env set AZURE_TENANT_ID "<workforce-tenant-id>"
azd env set AZURE_SUBSCRIPTION_ID "<identity-subscription-id>"
azd env set AZURE_LOCATION "canadaeast"
azd env set TENANT_DOMAIN_PREFIX "<available-tenant-domain-prefix>"
azd env set TENANT_DISPLAY_NAME "Portal Customers"
azd provision
azd env get-value externalIdTenantId
```

Save the output tenant ID for stages 3 and 4. Set
`IDENTITY_RESOURCE_GROUP_NAME` before provisioning if not using `rg-identity`.
The tenant data location defaults to `United States`, and its country code
defaults to `CA`; override them with `TENANT_DATA_LOCATION` and
`TENANT_COUNTRY_CODE` if needed. Tenant data location is separate from the Azure
resource region and cannot be set to `canadaeast` in this template. Canada East
resources do not guarantee that tenant identity data remains in Canada; review
[Microsoft's data residency guidance](https://learn.microsoft.com/en-us/entra/fundamentals/data-residency).

### 2. Management subscription: logging

From the stage 1 directory:

```powershell
Set-Location ..\02-logging
azd env new external-id-logging
azd env set AZURE_TENANT_ID "<workforce-tenant-id>"
azd env set AZURE_SUBSCRIPTION_ID "<management-subscription-id>"
azd env set AZURE_LOCATION "canadaeast"
azd env set WORKSPACE_NAME "<log-analytics-workspace-name>"
azd env set EVENT_HUB_NAMESPACE_NAME "<globally-unique-event-hub-namespace>"
azd provision
azd env get-value workspaceResourceId
```

Save the workspace resource ID for stage 4. Optionally set
`MANAGEMENT_RESOURCE_GROUP_NAME` and `EVENT_HUB_NAME` before provisioning.
Export is disabled initially. The default resource group names are fixed, not
derived from the azd environment; use distinct names and globally unique
resource names for separate deployments.

### 3. Management subscription: Lighthouse

Create the required group in the External ID tenant first. From stage 2:

```powershell
Set-Location ..\03-lighthouse
azd env new external-id-lighthouse
azd env set AZURE_TENANT_ID "<workforce-tenant-id>"
azd env set AZURE_SUBSCRIPTION_ID "<management-subscription-id>"
azd env set AZURE_LOCATION "canadaeast"
azd env set EXTERNAL_TENANT_ID "<external-id-tenant-id>"
azd env set LIGHTHOUSE_PRINCIPAL_ID "<external-id-group-or-user-object-id>"
azd env set LIGHTHOUSE_PRINCIPAL_DISPLAY_NAME "<principal-display-name>"
azd provision
```

If you changed `MANAGEMENT_RESOURCE_GROUP_NAME` in stage 2, set it to the same
value in this environment before provisioning.

### 4. External ID tenant: diagnostics

From stage 3, sign in with Azure CLI to the External ID tenant and deploy the
tenant-scoped template. Follow the temporary root-scope access instructions in
the template header and remove that access and elevation afterwards.

```powershell
Set-Location ..\04-diagnostics
az login --tenant "<external-id-tenant-id>" --allow-no-subscriptions
az deployment tenant create --location canadaeast --template-file main.bicep `
  --parameters workspaceResourceId="<workspace-resource-id>"
```

If diagnostics deployment is blocked, configure it in the Entra admin center
([Microsoft guide](https://learn.microsoft.com/en-us/entra/external-id/customers/how-to-azure-monitor)).

### 5. Enable data export

Once the required log tables exist, return to the logging project. Ensure azd
is authenticated to the workforce tenant, then enable export:

```powershell
Set-Location ..\02-logging
azd env set ENABLE_DATA_EXPORT true
azd provision
```

The export remains enabled for subsequent provisions while that environment
value is `true`. If the tenant does not emit every table listed in
`modules/logging.bicep`, remove the unavailable tables before enabling export.
An unsupported table can be accepted by the rule but export no data; check
[Azure Monitor's export limitations](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/logs-data-export).
App registrations, user flows, and Power Pages configuration remain separate.

## QRadar log source

Configure the Microsoft Azure Event Hubs protocol using
[IBM's setup instructions](https://www.ibm.com/docs/en/dsm?topic=options-configuring-microsoft-azure-event-hubs-communicate-qradar)
and [protocol options](https://www.ibm.com/docs/en/dsm?topic=options-microsoft-azure-event-hubs-protocol-configuration):

| QRadar setting | Value |
| --- | --- |
| Event Hub authentication | SAS; use the **event-hub-level** `qradar-listen` connection string, including its `EntityPath`. The policy grants Listen only. |
| Consumer group | `qradar`, reserved for this QRadar device; do not use `$Default` or share this group with another device. |
| Storage authentication | SAS connection string for the checkpoint account, or an account-key connection string. The template creates the private `qradar` blob container. |

Find the namespace ID, Event Hub name, and checkpoint account name with
`azd env get-values` in `02-logging`. Retrieve connection strings securely
from Azure and enter them directly in QRadar; do not commit or log them.
For a storage account SAS, IBM specifies Blob service, Container and Object
resource types, and Read, Write, Delete, and List permissions. Use a suitable
expiry and rotate the SAS. An account key grants broader access; the dedicated
checkpoint account has shared-key authorization enabled for either option.
QRadar must be able to create block blobs in the `qradar` container.

Allow outbound TCP 5671 from the QRadar Event Collector to
`<namespace>.servicebus.windows.net` and TCP 443 to
`<storage-account>.blob.core.windows.net`, with working DNS and network access.
Check firewall and private-network rules in the actual deployment.

Confirm events arrive, QRadar checkpoints advance, and each required event type
is parsed and mapped correctly. Event Hubs collection alone does not guarantee
that a QRadar DSM can parse the Log Analytics export format; test representative
events and configure a suitable parser if needed. Data export sends new records
only, not historical records. Monitor export failures, Event Hubs throughput,
and QRadar ingestion lag: the Event Hub retains events for seven days, and
Azure Monitor can discard export data after its retry period.

## Assumptions

- Upload infrastructure is deployed in a separate Application or Project subscription, not the Identity or Management subscription.
- Each subscription is targeted with its own deployment scope; the diagnostic setting is a tenant-level resource in the External ID tenant and needs an admin there plus `Log Analytics Contributor` on the workspace.
- The External ID tenant is a separate Entra tenant with no subscription of its own, so **Azure Lighthouse** delegates the logging resource group to it.
- Log Analytics is the primary log store; Event Hub is fed via workspace data export so QRadar reads from one governed pipeline. (Alternative: add a direct diagnostic destination to Event Hub.)
- Power Pages, app registrations and user flows are configured outside Bicep (Microsoft Graph).

## Layout

```
infra/external-id/
  01-identity/       # Identity subscription, azd
  02-logging/        # Management subscription, azd
  03-lighthouse/     # Management subscription, azd
  04-diagnostics/    # External ID tenant, Azure CLI
  modules/
```
