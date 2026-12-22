import QtQuick
import "../shared/Tokens.js" as Tokens

// Bluetooth: ligar/desligar adaptador, buscar dispositivos próximos, parear,
// conectar/desconectar e esquecer via bluetoothctl através do SystemBridge.
Page {
  id: page

  title: app.t("page.bluetooth")
  intro: app.t("intro.bluetooth")
  glyph: "bluetooth"
  tint: Theme.macBlue

  readonly property var pairedDevices: app.system.btDevices || []
  readonly property var discoveredDevices: app.system.btDiscovered || []

  Group {
    footer: !app.system.btAvailable ? app.t("bt.unavailable")
      : (!app.system.btEnabled ? app.t("bt.turnedOffHint") : "")

    FormRow {
      glyph: "bluetooth"
      glyphColor: app.system.btEnabled ? Theme.macBlue : Theme.macGraphite
      label: app.t("bt.toggle")
      description: !app.system.btAvailable ? app.t("window.unavailable")
        : (app.system.btEnabled ? app.t("bt.on") : app.t("bt.off"))
      enabled: app.system.btAvailable

      PushButton {
        visible: app.system.btAvailable && app.system.btEnabled
        glyph: "search"
        text: app.system.btScanning ? app.t("bt.scanning") : app.t("bt.scan")
        enabled: !app.system.btScanning && !app.system.btBusy
        onClicked: app.system.startBluetoothScan()
      }

      PushButton {
        visible: app.system.btAvailable && app.system.btEnabled
        glyph: "refresh"
        text: app.t("bt.refresh")
        enabled: !app.system.btBusy
        onClicked: app.system.refreshBluetooth()
      }

      MacSwitch {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        checked: app.system.btEnabled
        enabled: app.system.btAvailable
        onToggled: app.system.setBluetoothEnabled(!app.system.btEnabled)
      }
    }
  }

  // Banner discreto de erro
  Rectangle {
    visible: String(app.system.btError || "") !== ""
    width: parent.width
    height: btErrorLabel.implicitHeight + 20
    radius: Theme.groupRadius
    color: Tokens.withAlpha(Theme.macRed, Theme.dark ? 0.16 : 0.10)
    border.width: 1
    border.color: Tokens.withAlpha(Theme.macRed, Theme.dark ? 0.36 : 0.28)
    antialiasing: true

    Row {
      x: Theme.rowPadX
      width: parent.width - Theme.rowPadX * 2
      anchors.verticalCenter: parent.verticalCenter
      spacing: 10

      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 8
        height: 8
        radius: 4
        color: Theme.macRed
      }

      Label {
        id: btErrorLabel
        width: parent.width - 18
        text: String(app.system.btError || "")
        color: Theme.macRed
        font.pixelSize: Theme.small
        wrapMode: Text.WordWrap
        lineHeight: 1.15
      }
    }
  }

  // Dispositivos pareados
  Group {
    visible: app.system.btAvailable && app.system.btEnabled
    title: app.t("bt.myDevices")

    FormRow {
      visible: page.pairedDevices.length === 0
      label: app.t("bt.empty")
      labelItem.color: Theme.secondary
    }

    Repeater {
      model: page.pairedDevices

      FormRow {
        id: devRow
        required property var modelData
        label: modelData.name || modelData.mac
        description: modelData.connected ? app.t("bt.connected") : app.t("bt.notConnected")
        glyph: "bluetooth"
        glyphColor: modelData.connected ? Theme.macBlue : Theme.macGraphite

        Rectangle {
          visible: devRow.modelData.connected
          anchors.verticalCenter: parent ? parent.verticalCenter : undefined
          width: 8
          height: 8
          radius: 4
          color: Theme.macGreen
        }

        PushButton {
          kind: "plain"
          text: app.t("bt.forget")
          enabled: !app.system.btBusy
          onClicked: app.system.removeBluetoothDevice(devRow.modelData.mac)
        }

        PushButton {
          kind: devRow.modelData.connected ? "normal" : "primary"
          text: devRow.modelData.connected ? app.t("bt.disconnect") : app.t("bt.connect")
          enabled: !app.system.btBusy
          onClicked: app.system.toggleBluetoothDevice(devRow.modelData.mac, devRow.modelData.connected)
        }
      }
    }
  }

  // Outros dispositivos descobertos (não pareados)
  Group {
    visible: app.system.btAvailable && app.system.btEnabled
      && (app.system.btScanning || page.discoveredDevices.length > 0)
    title: app.t("bt.otherDevices")

    FormRow {
      visible: app.system.btScanning && page.discoveredDevices.length === 0
      label: app.t("bt.scanningNearby")
      labelItem.color: Theme.secondary
    }

    Repeater {
      model: page.discoveredDevices

      FormRow {
        id: discRow
        required property var modelData
        label: modelData.name || modelData.mac
        description: modelData.mac
        glyph: "bluetooth"
        glyphColor: Theme.macGraphite

        PushButton {
          kind: "primary"
          text: app.t("bt.pair")
          enabled: !app.system.btBusy
          onClicked: app.system.pairBluetoothDevice(discRow.modelData.mac)
        }
      }
    }
  }
}
