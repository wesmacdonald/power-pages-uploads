using './main.bicep'

param location = readEnvironmentVariable('AZURE_LOCATION', 'canadaeast')
param managementResourceGroupName = readEnvironmentVariable('MANAGEMENT_RESOURCE_GROUP_NAME', 'rg-management-logging')
param workspaceName = readEnvironmentVariable('WORKSPACE_NAME')
param eventHubNamespaceName = readEnvironmentVariable('EVENT_HUB_NAMESPACE_NAME')
param eventHubName = readEnvironmentVariable('EVENT_HUB_NAME', 'qradar-entra-logs')
param enableDataExport = bool(readEnvironmentVariable('ENABLE_DATA_EXPORT', 'false'))
param tags = {
  workload: 'power-pages-external-id'
}
