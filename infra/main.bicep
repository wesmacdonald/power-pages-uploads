targetScope = 'subscription'

@description('Name of the azd environment.')
param environmentName string

@description('Azure region for the resources.')
param location string

var suffix = uniqueString(subscription().id, environmentName)
var tags = {
  'azd-env-name': environmentName
}

resource resourceGroup 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: 'rg-ppuploads-${suffix}'
  location: location
  tags: tags
}

module uploads './uploads.bicep' = {
  name: 'uploads'
  scope: resourceGroup
  params: {
    location: location
    suffix: suffix
    tags: tags
  }
}

output AZURE_RESOURCE_GROUP string = resourceGroup.name
output AZURE_STORAGE_ACCOUNT_NAME string = uploads.outputs.storageAccountName
output AZURE_STORAGE_CONTAINER_NAME string = uploads.outputs.containerName
output AZURE_EVENT_GRID_TOPIC_NAME string = uploads.outputs.eventGridTopicName
output AZURE_EVENT_GRID_TOPIC_ID string = uploads.outputs.eventGridTopicId
