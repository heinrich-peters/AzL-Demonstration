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
        provisionVMAgent: false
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

output machineResourceId string = machine.id
output vmInstanceResourceId string = instance.id
output networkInterfaceId string = nic.id
output guestComputerName string = computerName
