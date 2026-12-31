# Power Pages uploads

Azure Developer CLI (`azd`) and Bicep provision the Azure foundation for the
[secure Power Pages file uploads reference architecture](https://learn.microsoft.com/en-us/power-platform/architecture/reference-architectures/secure-power-pages-file-uploads).

**This is not a complete or production-ready upload solution.** Provisioning
does not configure Power Pages, an event subscription or Power Automate, and
does not enforce the article's no-access-before-scan rule. Do not expose uploads
to users until the access controls and integrations below are implemented and
tested end to end.

## Azure resources

Each azd environment provisions a resource group containing a StorageV2 account,
a private `quarantine` blob container, Defender for Storage with on-upload
malware scanning and sensitive data discovery, and an Event Grid custom topic
for scan results. The topic uses the Event Grid schema and is in the storage
account's region, as required by the
[Defender configuration guidance](https://learn.microsoft.com/en-us/azure/defender-for-cloud/advanced-configurations-for-malware-scanning).
Defender may create additional managed resources and role assignments.

The storage account disallows public blob access and shared-key authorization;
it requires Microsoft Entra authorization. Both storage and the Event Grid
topic have public network endpoints. The topic's local authentication remains
enabled; restrict access to its keys and publishing permissions. The deployment
does not grant the Power Pages application access to storage.

Scanning has **no monthly GB cap**, to avoid deliberately stopping scanning
when a cap is reached. Defender for Storage, scanning, storage, and Event Grid
incur charges; review [pricing](https://azure.microsoft.com/pricing/details/defender-for-cloud/)
and set budgets and alerts before provisioning. Uncapped scanning is not a
guarantee that every upload is scanned.

## Provision

Prerequisites:

- Install [Azure Developer CLI](https://learn.microsoft.com/en-us/azure/developer/azure-developer-cli/install-azd).
- An Azure subscription and permissions to create a resource group, storage,
  Event Grid resources, Defender settings, and any Defender-managed identities
  and role assignments. Register `Microsoft.Storage`, `Microsoft.EventGrid`,
  and `Microsoft.Security` resource providers if needed.
- A region and subscription supporting the Defender for Storage features.

From the repository root in PowerShell:

```powershell
Set-Location infra\uploads
azd auth login
azd init
azd provision
```

Select the subscription and location when prompted. Resource names are
deterministic for the subscription and azd environment name. Run `azd env
get-values` for the resource group, storage account, container and Event Grid
topic identifiers. `azd provision` does not deploy an application. To remove the
environment and its data when no longer needed, use `azd down` after reviewing
its prompts.

Existing environments in the repository root's `.azure` directory are not
automatically available in `infra\uploads`. Before provisioning an existing
deployment, recreate its azd environment in the new project with the same
environment name, subscription, and location, and copy any other required
settings using `azd env set`. Review the old `.env` file locally if needed;
do not share or commit it. Preview changes before provisioning, and do not use
`azd down` as a migration step.

## Required integration and security work

1. Implement and verify a **fail-closed scan gate** before allowing downloads
   or downstream processing. Private container access only prevents anonymous
   access; it does not prevent an authorized Power Pages identity or another
   principal from reading unscanned blobs. Account keys, SAS tokens, broad RBAC
   roles, writable scan tags, and alternate download paths can bypass a
   tag-based gate. Design the upload and download identities, their permissions,
   and any conditional access carefully; test all access paths. Never treat a
   missing, failed, stale, or unrecognized result as clean, and ensure the
   result corresponds to the exact blob version being released.
2. Configure Power Pages to upload to this account and container using a
   supported Microsoft Entra-based integration, with only the permissions
   needed by the chosen design. Follow
   [Enable Azure storage](https://learn.microsoft.com/en-us/power-pages/configure/enable-azure-storage)
   and apply the scan gate before enabling access. The legacy connection-string
   integration requires shared-key access and will not work with this template;
   enabling shared keys can bypass identity-based controls. Native Azure Blob
   attachment uploads have a documented maximum of 10 GB per file; verify the
   limits of the particular Power Pages upload method used.
3. Configure an Event Grid subscription and a Power Automate flow or another
   trusted handler for the custom topic. Verify Defender can publish results
   and that the handler receives them. Process only a verified clean result;
   handle malicious, failed, missing and delayed results, retries and duplicate
   events. Event Grid events and blob tags are not by themselves a quarantine
   or access control mechanism. Configure alerting and monitoring for scanning
   and delivery failures.
4. Configure the destination and permissions for clean files, as well as a
   safe remediation process for malicious files. Test uploads, blocked
   downloads, clean release, malicious files, and scan/delivery failures before
   production. Scanning is asynchronous, subject to eligibility and service
   limits, and can fail or be delayed; see the
   [malware scanning documentation](https://learn.microsoft.com/en-us/azure/defender-for-cloud/introduction-malware-scanning).

Power Pages configuration, scan-gating policy, event subscription, flow,
destination, alerting, and their permissions are intentionally not deployed
here: they depend on the target Power Platform environment and access design.

## Entra External ID

The ordered deployment stages in `infra/external-id/` provision an External ID
tenant with Log Analytics and QRadar log forwarding. The stages use separate
azd projects and a tenant-scoped Azure CLI deployment; see the
[architecture and deployment order](docs/architecture.md).
