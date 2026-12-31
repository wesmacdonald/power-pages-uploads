// Deploy after Identity, logging and Lighthouse, signed in to the External ID tenant.
// Tenant deployments need rights at root scope "/". A Global Administrator must first elevate access
// (Entra ID > Properties > Access management for Azure resources), then:
//   az role assignment create --assignee <objectId> --role Contributor --scope /
// Remove that assignment and the elevation afterwards. The caller must also be the Lighthouse principal
// (or in that group) and hold Security Administrator.
//   az login --tenant <externalIdTenantId> --allow-no-subscriptions
//   az deployment tenant create -l <region> -f main.bicep -p workspaceResourceId=<logging output>
targetScope = 'tenant'

@description('Resource ID of the Log Analytics workspace in the Management subscription.')
param workspaceResourceId string

param diagnosticSettingName string = 'send-all-to-law'

param logCategories array = [
  'AuditLogs'
  'SignInLogs'
  'NonInteractiveUserSignInLogs'
  'ServicePrincipalSignInLogs'
  'ManagedIdentitySignInLogs'
  'ProvisioningLogs'
  'RiskyUsers'
  'UserRiskEvents'
  'MicrosoftGraphActivityLogs'
]

resource diag 'microsoft.aadiam/diagnosticSettings@2017-04-01' = {
  name: diagnosticSettingName
  scope: tenant()
  properties: {
    workspaceId: workspaceResourceId
    logs: [for category in logCategories: {
      category: category
      enabled: true
    }]
  }
}
