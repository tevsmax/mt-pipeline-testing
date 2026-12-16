targetScope = 'resourceGroup'

param owner string = 'max'

@allowed(['dev', 'prd'])
param environmentName string

param location string = resourceGroup().location

@description('Fire the alert when average availability drops below this %')
param availabilityThreshold int

@description('Supplied by the pipeline from a GitHub secret; never stored in the repo')
param alertEmail string

var suffix = take(uniqueString(resourceGroup().id), 8)

resource sa 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'stlab${environmentName}${suffix}'
  location: location
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
  }
  tags: {
    environment: environmentName
    managedBy: 'github-actions'
  }
}

resource ag 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: 'ag-cicdlab-${environmentName}'
  location: 'global'
  properties: {
    groupShortName: 'lab${environmentName}'
    enabled: true
    emailReceivers: [
      {
        name: 'owner'
        emailAddress: alertEmail
        useCommonAlertSchema: true
      }
    ]
  }
}

resource alert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-${sa.name}-availability'
  location: 'global'
  properties: {
    severity: 1
    enabled: true
    scopes: [ sa.id ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'availability'
          metricName: 'Availability'
          metricNamespace: 'Microsoft.Storage/storageAccounts'
          operator: 'LessThan'
          threshold: availabilityThreshold
          timeAggregation: 'Average'
        }
      ]
    }
    actions: [ { actionGroupId: ag.id } ]
  }
}

output storageAccountName string = sa.name
