// Deploy to the Management subscription:
//   az deployment sub create -l <region> -f main.bicep -p parameters/main.bicepparam
// The caller needs Contributor on both subscriptions.
targetScope = 'subscription'

@description('Azure region for resource groups and logging resources.')
param location string = 'canadacentral'

@description('Subscription ID of the Identity subscription.')
param identitySubscriptionId string

param identityResourceGroupName string = 'rg-identity'
param managementResourceGroupName string = 'rg-management-logging'

param workspaceName string
param eventHubNamespaceName string
param eventHubName string = 'qradar-entra-logs'

param tenantDomainPrefix string
param tenantDisplayName string
param tenantLocation string = 'United States'
param countryCode string = 'CA'

param tags object = {}

resource mgmtRg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: managementResourceGroupName
  location: location
  tags: tags
}

module logging 'modules/logging.bicep' = {
  name: 'logging'
  scope: mgmtRg
  params: {
    location: location
    workspaceName: workspaceName
    eventHubNamespaceName: eventHubNamespaceName
    eventHubName: eventHubName
    tags: tags
  }
}

module identity 'modules/identitySubscription.bicep' = {
  name: 'identity'
  scope: subscription(identitySubscriptionId)
  params: {
    location: location
    resourceGroupName: identityResourceGroupName
    tenantDomainPrefix: tenantDomainPrefix
    tenantDisplayName: tenantDisplayName
    tenantLocation: tenantLocation
    countryCode: countryCode
    tags: tags
  }
}

output workspaceResourceId string = logging.outputs.workspaceId
output eventHubNamespaceId string = logging.outputs.eventHubNamespaceId
output externalIdTenantDomain string = identity.outputs.tenantDomain
