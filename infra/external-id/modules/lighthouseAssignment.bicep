param registrationDefinitionId string

resource assignment 'Microsoft.ManagedServices/registrationAssignments@2022-10-01' = {
  name: guid(resourceGroup().id, registrationDefinitionId)
  properties: {
    registrationDefinitionId: registrationDefinitionId
  }
}
