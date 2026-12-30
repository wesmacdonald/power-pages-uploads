using './main.bicep'

param location = readEnvironmentVariable('AZURE_LOCATION', 'canadaeast')
param identitySubscriptionId = readEnvironmentVariable('IDENTITY_SUBSCRIPTION_ID')
param identityResourceGroupName = readEnvironmentVariable('IDENTITY_RESOURCE_GROUP_NAME', 'rg-identity')
param managementResourceGroupName = readEnvironmentVariable('MANAGEMENT_RESOURCE_GROUP_NAME', 'rg-management-logging')
param workspaceName = readEnvironmentVariable('WORKSPACE_NAME')
param eventHubNamespaceName = readEnvironmentVariable('EVENT_HUB_NAMESPACE_NAME')
param eventHubName = readEnvironmentVariable('EVENT_HUB_NAME', 'qradar-entra-logs')
param tenantDomainPrefix = readEnvironmentVariable('TENANT_DOMAIN_PREFIX')
param tenantDisplayName = readEnvironmentVariable('TENANT_DISPLAY_NAME')
param tenantLocation = readEnvironmentVariable('TENANT_DATA_LOCATION', 'United States')
param countryCode = readEnvironmentVariable('TENANT_COUNTRY_CODE', 'CA')
param enableDataExport = bool(readEnvironmentVariable('ENABLE_DATA_EXPORT', 'false'))
param tags = {
  workload: 'power-pages-external-id'
}
