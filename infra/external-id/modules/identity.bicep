@description('Domain prefix; tenant becomes <prefix>.onmicrosoft.com.')
param tenantDomainPrefix string

@description('Display name of the External ID tenant.')
param tenantDisplayName string

@description('Data location of the tenant.')
@allowed([
  'United States'
  'Europe'
  'Asia Pacific'
  'Australia'
])
param tenantLocation string = 'United States'

@description('Two-letter country code for the tenant.')
param countryCode string = 'CA'

param tags object = {}

resource externalTenant 'Microsoft.AzureActiveDirectory/ciamDirectories@2023-05-17-preview' = {
  name: '${tenantDomainPrefix}.onmicrosoft.com'
  location: tenantLocation
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'A0'
  }
  properties: {
    createTenantProperties: {
      displayName: tenantDisplayName
      countryCode: countryCode
    }
  }
}

output tenantResourceId string = externalTenant.id
output tenantDomain string = externalTenant.name
output tenantId string = externalTenant.properties.tenantId
