using './main.bicep'

param externalTenantId = readEnvironmentVariable('EXTERNAL_TENANT_ID')
param principalId = readEnvironmentVariable('LIGHTHOUSE_PRINCIPAL_ID')
param principalDisplayName = readEnvironmentVariable('LIGHTHOUSE_PRINCIPAL_DISPLAY_NAME')
param managementResourceGroupName = readEnvironmentVariable('MANAGEMENT_RESOURCE_GROUP_NAME', 'rg-management-logging')
