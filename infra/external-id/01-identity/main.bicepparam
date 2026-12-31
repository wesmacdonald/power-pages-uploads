using './main.bicep'

param location = readEnvironmentVariable('AZURE_LOCATION', 'canadaeast')
param identityResourceGroupName = readEnvironmentVariable('IDENTITY_RESOURCE_GROUP_NAME', 'rg-identity')
param tenantDomainPrefix = readEnvironmentVariable('TENANT_DOMAIN_PREFIX')
param tenantDisplayName = readEnvironmentVariable('TENANT_DISPLAY_NAME')
param tenantLocation = readEnvironmentVariable('TENANT_DATA_LOCATION', 'United States')
param countryCode = readEnvironmentVariable('TENANT_COUNTRY_CODE', 'CA')
param tags = {
  workload: 'power-pages-external-id'
}
