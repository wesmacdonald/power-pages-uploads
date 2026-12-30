// Delegates the logging resource group to the External ID tenant (Azure Lighthouse).
// Run after main.bicep, signed in to the workforce tenant as Owner of the Management subscription:
//   az deployment sub create -l <region> --subscription <managementSubscriptionId> -f lighthouse.bicep \
//     -p externalTenantId=<externalIdTenantId> principalId=<objectId> principalDisplayName='<name>'
targetScope = 'subscription'

@description('Tenant ID of the External ID tenant.')
param externalTenantId string

@description('Object ID of a group (preferred) or user IN THE EXTERNAL TENANT holding Security Administrator.')
param principalId string

param principalDisplayName string

param managementResourceGroupName string = 'rg-management-logging'

var roleDefinitionIds = [
  '92aaf0da-9dab-42b6-94a3-d43ce8d16293' // Log Analytics Contributor
  '749f88d5-cbae-40b8-bcfc-e573ddc772fa' // Monitoring Contributor
]

var definitionName = guid(subscription().id, managementResourceGroupName, externalTenantId)

resource definition 'Microsoft.ManagedServices/registrationDefinitions@2022-10-01' = {
  name: definitionName
  properties: {
    registrationDefinitionName: 'External ID log delivery'
    description: 'Lets the External ID tenant send diagnostic logs to the Log Analytics workspace.'
    managedByTenantId: externalTenantId
    authorizations: [for roleId in roleDefinitionIds: {
      principalId: principalId
      principalIdDisplayName: principalDisplayName
      roleDefinitionId: roleId
    }]
  }
}

module assignment 'modules/lighthouseAssignment.bicep' = {
  name: 'lighthouse-assignment'
  scope: resourceGroup(managementResourceGroupName)
  params: {
    registrationDefinitionId: definition.id
  }
}
