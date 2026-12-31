// Deploy to the Management subscription. Full order: docs/architecture.md.
targetScope = 'subscription'

@description('Azure region for resource groups and logging resources.')
param location string = 'canadaeast'

param managementResourceGroupName string = 'rg-management-logging'

param workspaceName string
param eventHubNamespaceName string
param eventHubName string = 'qradar-entra-logs'

@description('Set to true on a second run, once logs have reached the workspace.')
param enableDataExport bool = false

param tags object = {}

resource mgmtRg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: managementResourceGroupName
  location: location
  tags: tags
}

module logging '../modules/logging.bicep' = {
  name: 'logging'
  scope: mgmtRg
  params: {
    location: location
    workspaceName: workspaceName
    eventHubNamespaceName: eventHubNamespaceName
    eventHubName: eventHubName
    enableDataExport: enableDataExport
    tags: tags
  }
}

output workspaceResourceId string = logging.outputs.workspaceId
output eventHubNamespaceId string = logging.outputs.eventHubNamespaceId
output eventHubName string = logging.outputs.eventHubName
output checkpointStorageAccountName string = logging.outputs.checkpointStorageAccountName
