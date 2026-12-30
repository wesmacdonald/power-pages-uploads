@description('Azure region for the resources.')
param location string

@description('Unique suffix for resource names.')
param suffix string

@description('Tags applied to the resources.')
param tags object

var containerName = 'quarantine'

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'ppuploads${suffix}'
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    accessTier: 'Hot'
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storageAccount
  name: 'default'
}

resource quarantine 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: containerName
  properties: {
    publicAccess: 'None'
  }
}

resource scanResultsTopic 'Microsoft.EventGrid/topics@2025-02-15' = {
  name: 'egt-ppuploads-${suffix}'
  location: location
  tags: tags
  properties: {
    inputSchema: 'EventGridSchema'
    publicNetworkAccess: 'Enabled'
  }
}

resource defender 'Microsoft.Security/defenderForStorageSettings@2025-01-01' = {
  scope: storageAccount
  name: 'current'
  properties: {
    isEnabled: true
    overrideSubscriptionLevelSettings: true
    malwareScanning: {
      onUpload: {
        isEnabled: true
        capGBPerMonth: -1
      }
      scanResultsEventGridTopicResourceId: scanResultsTopic.id
    }
    sensitiveDataDiscovery: {
      isEnabled: true
    }
  }
}

output storageAccountName string = storageAccount.name
output containerName string = quarantine.name
output eventGridTopicName string = scanResultsTopic.name
output eventGridTopicId string = scanResultsTopic.id
