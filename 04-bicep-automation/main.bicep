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

var bgInfoInstaller = loadTextContent('Install-BGInfo.ps1')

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
        provisionVMAgent: true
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

resource windowsOpenSsh 'Microsoft.HybridCompute/machines/extensions@2024-07-10' = {
  parent: machine
  name: 'WindowsOpenSSH'
  location: location
  tags: workshopTags
  properties: {
    publisher: 'Microsoft.Azure.OpenSSH'
    type: 'WindowsOpenSSH'
    typeHandlerVersion: '3.0.1.0'
    autoUpgradeMinorVersion: true
  }
  dependsOn: [
    instance
  ]
}

resource bgInfo 'Microsoft.HybridCompute/machines/extensions@2024-07-10' = {
  parent: machine
  name: 'configureBGInfo'
  location: location
  tags: workshopTags
  properties: {
    publisher: 'Microsoft.Compute'
    type: 'CustomScriptExtension'
    typeHandlerVersion: '1.10'
    autoUpgradeMinorVersion: true
    protectedSettings: {
      commandToExecute: 'powershell.exe -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference = \'Stop\'; & ([scriptblock]::Create([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(\'${base64(bgInfoInstaller)}\')))) -ExpectedComputerName \'${computerName}\'"'
    }
  }
  dependsOn: [
    windowsOpenSsh
  ]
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
    bgInfo
  ]
}

output machineResourceId string = machine.id
output vmInstanceResourceId string = instance.id
output networkInterfaceId string = nic.id
output guestComputerName string = computerName
