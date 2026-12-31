@description('Azure region for logging resources.')
param location string

@description('Log Analytics workspace name.')
param workspaceName string

@description('Event Hub namespace name (globally unique).')
param eventHubNamespaceName string

@description('Event Hub that QRadar consumes from.')
param eventHubName string = 'qradar-entra-logs'

@description('Log Analytics retention in days.')
@minValue(30)
@maxValue(730)
param retentionInDays int = 90

@description('Event Hub throughput units (auto-inflate is enabled up to the max).')
param eventHubCapacity int = 1

param eventHubMaxThroughputUnits int = 4

@description('Storage account QRadar uses for Event Hub checkpoints (globally unique).')
@maxLength(24)
param checkpointStorageAccountName string = 'stqr${uniqueString(resourceGroup().id)}'

@description('Enable only after logs have reached the workspace: export fails for tables that do not exist yet.')
param enableDataExport bool = false

@description('Workspace tables exported to Event Hub for QRadar.')
param exportTables array = [
  'AADRiskyUsers'
  'AADUserRiskEvents'
  'MicrosoftGraphActivityLogs'
  'SigninLogs'
  'AuditLogs'
  'AADNonInteractiveUserSignInLogs'
  'AADServicePrincipalSignInLogs'
  'AADManagedIdentitySignInLogs'
  'AADProvisioningLogs'
]

param tags object = {}

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: retentionInDays
  }
}

// Data export requires Standard tier or higher.
resource namespace 'Microsoft.EventHub/namespaces@2024-01-01' = {
  name: eventHubNamespaceName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Standard'
    capacity: eventHubCapacity
  }
  properties: {
    minimumTlsVersion: '1.2'
    isAutoInflateEnabled: true
    maximumThroughputUnits: eventHubMaxThroughputUnits
  }
}

resource hub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' = {
  parent: namespace
  name: eventHubName
  properties: {
    partitionCount: 4
    messageRetentionInDays: 7
  }
}

resource qradarGroup 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2024-01-01' = {
  parent: hub
  name: 'qradar'
}

// Listen-only policy for the QRadar Event Hub log source.
resource qradarListen 'Microsoft.EventHub/namespaces/eventhubs/authorizationRules@2024-01-01' = {
  parent: hub
  name: 'qradar-listen'
  properties: {
    rights: [
      'Listen'
    ]
  }
}

// Shared key access supports the QRadar storage SAS or account-key connection string.
resource checkpointStorage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: checkpointStorageAccountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    allowBlobPublicAccess: false
    allowSharedKeyAccess: true
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource checkpointBlobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: checkpointStorage
  name: 'default'
}

resource qradarCheckpoints 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: checkpointBlobService
  name: 'qradar'
  properties: {
    publicAccess: 'None'
  }
}

resource export 'Microsoft.OperationalInsights/workspaces/dataExports@2020-08-01' = if (enableDataExport) {
  parent: workspace
  name: 'export-to-qradar'
  dependsOn: [
    hub
  ]
  properties: {
    destination: {
      resourceId: namespace.id
      metaData: {
        eventHubName: eventHubName
      }
    }
    tableNames: exportTables
    enable: true
  }
}

output workspaceId string = workspace.id
output workspaceName string = workspace.name
output eventHubNamespaceId string = namespace.id
output eventHubName string = hub.name
output checkpointStorageAccountName string = checkpointStorage.name
