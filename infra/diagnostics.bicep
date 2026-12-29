// Deploy AFTER main.bicep, signed in to the External ID tenant:
//   az login --tenant <externalIdTenantId>
//   az deployment tenant create -l <region> -f diagnostics.bicep -p workspaceResourceId=<output of main>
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
