using '../main.bicep'

param location = 'canadacentral'
param identitySubscriptionId = '00000000-0000-0000-0000-000000000000'
param workspaceName = 'law-mgmt-entra-extid'
param eventHubNamespaceName = 'evhns-mgmt-entra-extid'
param tenantDomainPrefix = 'contosoportal'
param tenantDisplayName = 'Contoso Portal Customers'
param enableDataExport = false
param tags = {
  workload: 'power-pages-external-id'
}
