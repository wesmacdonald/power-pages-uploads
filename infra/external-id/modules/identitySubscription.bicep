targetScope = 'subscription'

param location string
param resourceGroupName string
param tenantDomainPrefix string
param tenantDisplayName string
param tenantLocation string
param countryCode string
param tags object = {}

resource rg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: resourceGroupName
  location: location
  tags: tags
}

module identity 'identity.bicep' = {
  name: 'identity'
  scope: rg
  params: {
    tenantDomainPrefix: tenantDomainPrefix
    tenantDisplayName: tenantDisplayName
    tenantLocation: tenantLocation
    countryCode: countryCode
    tags: tags
  }
}

output tenantDomain string = identity.outputs.tenantDomain
output tenantId string = identity.outputs.tenantId
