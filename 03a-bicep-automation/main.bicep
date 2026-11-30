targetScope = 'resourceGroup'

param location string
param vmName string
@maxLength(15)
param computerName string
param adminUsername string
@secure()
param adminPassword string
param customLocationId string
param imageId string
param logicalNetworkId string
param storagePathId string
@minLength(1)
param dnsServers array
param joinDomain bool = false
param domainName string = ''
param domainOuPath string = ''
param domainJoinUsername string = ''
@secure()
param domainJoinPassword string = ''

var workshopTags = {
  Workshop: 'AzureLocalDisconnectedDemo'
  Purpose: 'Disposable'
  UseCase: 'BicepVM'
}

resource nic 'Microsoft.AzureStackHCI/networkInterfaces@2024-01-01' = {
  name: '${vmName}-nic'
  location: location
  extendedLocation: {
    name: customLocationId
    type: 'CustomLocation'
  }
  tags: workshopTags
  properties: {
    dnsSettings: {
      dnsServers: dnsServers
    }
    ipConfigurations: [
      {
        name: 'primary'
        properties: {
          subnet: {
            id: logicalNetworkId
          }
        }
      }
    ]
  }
}

resource machine 'Microsoft.HybridCompute/machines@2024-07-10' = {
  name: vmName
  location: location
  kind: 'HCI'
  identity: {
    type: 'SystemAssigned'
  }
  tags: workshopTags
  properties: {
    osType: 'Windows'
  }
}

resource instance 'Microsoft.AzureStackHCI/virtualMachineInstances@2024-01-01' = {
  name: 'default'
  scope: machine
  extendedLocation: {
    name: customLocationId
    type: 'CustomLocation'
  }
  properties: {
    hardwareProfile: {
      vmSize: 'Custom'
      processors: 2
      memoryMB: 4096
    }
    osProfile: {
      computerName: computerName
      adminUsername: adminUsername
      adminPassword: adminPassword
      windowsConfiguration: {
        provisionVMConfigAgent: true
        provisionVMAgent: joinDomain
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nic.id
        }
      ]
    }
    storageProfile: {
      imageReference: {
        id: imageId
      }
      osDisk: {
        osType: 'Windows'
      }
      vmConfigStoragePathId: storagePathId
    }
  }
}

resource domainJoin 'Microsoft.HybridCompute/machines/extensions@2024-07-10' = if (joinDomain) {
  parent: machine
  name: 'domainJoinExtension'
  location: location
  tags: workshopTags
  properties: {
    publisher: 'Microsoft.Compute'
    type: 'JsonADDomainExtension'
    typeHandlerVersion: '1.3'
    autoUpgradeMinorVersion: true
    settings: {
      Name: domainName
      OUPath: domainOuPath
      User: domainJoinUsername
      Restart: true
      Options: 3
    }
    protectedSettings: {
      Password: domainJoinPassword
    }
  }
  dependsOn: [
    instance
  ]
}

output machineResourceId string = machine.id
output vmInstanceResourceId string = instance.id
output networkInterfaceId string = nic.id
output guestComputerName string = computerName
