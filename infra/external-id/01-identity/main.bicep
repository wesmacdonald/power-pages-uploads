targetScope = 'subscription'

param location string
param identityResourceGroupName string = 'rg-identity'
param tenantDomainPrefix string
param tenantDisplayName string
param tenantLocation string = 'United States'
param countryCode string = 'CA'
param tags object = {}

module identity '../modules/identitySubscription.bicep' = {
  name: 'identity'
  scope: subscription()
  params: {
    location: location
    resourceGroupName: identityResourceGroupName
    tenantDomainPrefix: tenantDomainPrefix
    tenantDisplayName: tenantDisplayName
    tenantLocation: tenantLocation
    countryCode: countryCode
    tags: tags
  }
}

output externalIdTenantDomain string = identity.outputs.tenantDomain
output externalIdTenantId string = identity.outputs.tenantId
