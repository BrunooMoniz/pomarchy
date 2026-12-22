import QtQuick
import "../shared/Tokens.js" as Tokens

// Wi-Fi: alternar rádio, visualizar rede conectada (IP/Gateway/DNS, desconectar
// e esquecer) e conectar-se a outras redes (inclusive com senha inline) via
// NetworkManager (nmcli) através do SystemBridge.
Page {
  id: page

  title: app.t("page.wifi")
  intro: app.t("intro.wifi")
  glyph: "wifi"
  tint: Theme.macBlue

  property string passwordSsid: ""

  readonly property var activeNetwork: {
    let list = app.system.wifiNetworks || []
    for (let i = 0; i < list.length; i++) {
      if (list[i].active) return list[i]
    }
    return null
  }

  readonly property string currentSsid: page.activeNetwork
    ? String(page.activeNetwork.ssid || "")
    : String(app.system.wifiCurrentSsid || "")

  readonly property var otherNetworks: {
    let list = app.system.wifiNetworks || []
    let out = []
    for (let i = 0; i < list.length; i++) {
      if (!list[i].active) out.push(list[i])
    }
    return out
  }

  Connections {
    target: app.system
    function onWifiEnabledChanged() {
      if (!app.system.wifiEnabled) page.passwordSsid = ""
    }
    function onWifiCurrentSsidChanged() {
      if (page.passwordSsid && app.system.wifiCurrentSsid === page.passwordSsid) {
        page.passwordSsid = ""
      }
    }
  }

  component SignalBars: Row {
    property int strength: 0
    spacing: 2
    height: 14
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

    Repeater {
      model: 4
      Rectangle {
        required property int index
        readonly property bool lit: strength >= (index * 24 + 10)
        anchors.bottom: parent.bottom
        width: 3
        height: 4 + index * 3
        radius: 1.5
        color: lit ? Theme.label : Theme.tertiary
      }
    }
  }

  // Controle principal de Wi-Fi
  Group {
    footer: !app.system.wifiAvailable ? app.t("wifi.unavailable")
      : (!app.system.wifiEnabled ? app.t("wifi.turnedOffHint") : "")

    FormRow {
      glyph: "wifi"
      glyphColor: app.system.wifiEnabled ? Theme.macBlue : Theme.macGraphite
      label: app.t("wifi.toggle")
      description: !app.system.wifiAvailable ? app.t("window.unavailable")
        : (app.system.wifiEnabled
          ? (page.currentSsid ? app.t("wifi.connectedTo", page.currentSsid) : app.t("wifi.on"))
          : app.t("wifi.off"))
      enabled: app.system.wifiAvailable

      PushButton {
        visible: app.system.wifiAvailable && app.system.wifiEnabled
        glyph: "refresh"
        text: app.t("wifi.refresh")
        enabled: !app.system.wifiBusy
        onClicked: app.system.refreshWifi(true)
      }

      MacSwitch {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        checked: app.system.wifiEnabled
        enabled: app.system.wifiAvailable
        onToggled: app.system.setWifiEnabled(!app.system.wifiEnabled)
      }
    }
  }

  // Banner discreto de erro
  Rectangle {
    visible: String(app.system.wifiError || "") !== ""
    width: parent.width
    height: wifiErrorLabel.implicitHeight + 20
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
        id: wifiErrorLabel
        width: parent.width - 18
        text: String(app.system.wifiError || "")
        color: Theme.macRed
        font.pixelSize: Theme.small
        wrapMode: Text.WordWrap
        lineHeight: 1.15
      }
    }
  }

  // Rede atual conectada
  Group {
    visible: app.system.wifiAvailable && app.system.wifiEnabled && page.currentSsid !== ""
    title: app.t("wifi.currentNetwork")

    FormRow {
      label: page.currentSsid
      description: {
        let sec = page.activeNetwork ? String(page.activeNetwork.security || "").trim() : ""
        return (sec !== "" && sec !== "--" && sec.toLowerCase() !== "none") ? sec : app.t("wifi.open")
      }
      glyph: "wifi"
      glyphColor: Theme.macBlue

      Rectangle {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: connLabel.implicitWidth + 16
        height: 22
        radius: 11
        color: Tokens.withAlpha(Theme.macGreen, Theme.dark ? 0.22 : 0.16)

        Label {
          id: connLabel
          anchors.centerIn: parent
          text: app.t("wifi.connected")
          color: Theme.macGreen
          font.pixelSize: Theme.caption
          font.weight: Font.DemiBold
        }
      }

      SignalBars {
        visible: page.activeNetwork !== null
        strength: page.activeNetwork ? page.activeNetwork.signal : 0
      }

      PushButton {
        kind: "plain"
        text: app.t("wifi.forget")
        enabled: !app.system.wifiBusy
        onClicked: app.system.forgetWifi(page.currentSsid)
      }

      PushButton {
        text: app.t("wifi.disconnect")
        enabled: !app.system.wifiBusy
        onClicked: app.system.disconnectWifi()
      }
    }

    FormRow {
      visible: String(app.system.wifiIp || "") !== ""
      minHeight: 36
      label: app.t("wifi.ipAddress")

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: String(app.system.wifiIp || "")
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }

    FormRow {
      visible: String(app.system.wifiGateway || "") !== ""
      minHeight: 36
      label: app.t("wifi.gateway")

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: String(app.system.wifiGateway || "")
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }

    FormRow {
      visible: String(app.system.wifiDns || "") !== ""
      minHeight: 36
      label: app.t("wifi.dns")

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: String(app.system.wifiDns || "")
        color: Theme.secondary
        font.pixelSize: Theme.small
        elide: Text.ElideRight
        width: Math.min(implicitWidth, 320)
        horizontalAlignment: Text.AlignRight
      }
    }
  }

  // Outras redes disponíveis
  Group {
    visible: app.system.wifiAvailable && app.system.wifiEnabled
    title: app.t("wifi.otherNetworks")

    FormRow {
      visible: app.system.wifiBusy && page.otherNetworks.length === 0
      label: app.t("wifi.scanning")
      labelItem.color: Theme.secondary
    }

    FormRow {
      visible: !app.system.wifiBusy && page.otherNetworks.length === 0
      label: app.t("wifi.noneFound")
      labelItem.color: Theme.secondary
    }

    Repeater {
      model: page.otherNetworks

      Item {
        id: netItem
        required property var modelData

        readonly property string secText: String(modelData.security || "").trim()
        readonly property bool isOpen: secText === "" || secText === "--" || secText.toLowerCase() === "none"
        readonly property bool isSaved: modelData.saved === true
        readonly property bool askingPassword: page.passwordSsid === String(modelData.ssid || "")
        property bool showPassword: false

        width: parent ? parent.width : 0
        implicitHeight: netCol.implicitHeight

        Rectangle {
          visible: netItem.y > 0
          x: Theme.rowPadX
          width: netItem.width - Theme.rowPadX * 2
          height: 1
          color: Theme.separator
        }

        Column {
          id: netCol
          width: parent.width

          FormRow {
            label: netItem.modelData.ssid
            description: {
              let base = netItem.isOpen ? app.t("wifi.open") : netItem.secText
              return netItem.isSaved ? (base + " · " + app.t("wifi.saved")) : base
            }

            Glyph {
              visible: !netItem.isOpen
              anchors.verticalCenter: parent ? parent.verticalCenter : undefined
              name: "lock"
              size: 13
              color: Theme.secondary
            }

            SignalBars {
              strength: netItem.modelData.signal
            }

            PushButton {
              visible: netItem.isSaved
              kind: "plain"
              text: app.t("wifi.forget")
              enabled: !app.system.wifiBusy
              onClicked: app.system.forgetWifi(netItem.modelData.ssid)
            }

            PushButton {
              text: app.t("wifi.connect")
              enabled: !app.system.wifiBusy
              onClicked: {
                if (netItem.isOpen || netItem.isSaved) {
                  page.passwordSsid = ""
                  app.system.connectWifi(netItem.modelData.ssid, "")
                } else if (netItem.askingPassword) {
                  page.passwordSsid = ""
                } else {
                  netItem.showPassword = false
                  page.passwordSsid = String(netItem.modelData.ssid || "")
                }
              }
            }
          }

          // Barra inline de senha para redes protegidas ainda não salvas
          Item {
            id: pwdWrap
            visible: netItem.askingPassword
            width: parent.width
            implicitHeight: visible ? 48 : 0

            function submitPassword() {
              if (app.system.wifiBusy || pwdInput.text.length === 0) return
              let pwd = pwdInput.text
              let target = String(netItem.modelData.ssid || "")
              pwdInput.text = ""
              netItem.showPassword = false
              page.passwordSsid = ""
              app.system.connectWifi(target, pwd)
            }

            function cancelPassword() {
              pwdInput.text = ""
              netItem.showPassword = false
              page.passwordSsid = ""
            }

            onVisibleChanged: {
              if (visible) {
                pwdInput.text = ""
                Qt.callLater(function() { pwdInput.forceActiveFocus() })
              }
            }

            Row {
              x: Theme.rowPadX
              width: parent.width - Theme.rowPadX * 2
              anchors.verticalCenter: parent.verticalCenter
              anchors.verticalCenterOffset: -3
              spacing: 8

              Rectangle {
                width: Math.max(120, parent.width - togglePwdBtn.width - cancelPwdBtn.width - connectPwdBtn.width - 24)
                height: 30
                radius: 8
                antialiasing: true
                color: Theme.fieldFill
                border.width: pwdInput.activeFocus ? 1.5 : 1
                border.color: pwdInput.activeFocus ? Tokens.withAlpha(Theme.accent, 0.85) : Theme.fieldStroke
                Behavior on border.color { ColorAnimation { duration: Tokens.motion.instant } }

                Label {
                  anchors.left: parent.left
                  anchors.leftMargin: 10
                  anchors.right: parent.right
                  anchors.rightMargin: 10
                  anchors.verticalCenter: parent.verticalCenter
                  visible: pwdInput.text.length === 0
                  text: app.t("wifi.passwordPlaceholder")
                  color: Theme.secondary
                  font.pixelSize: Theme.body
                  elide: Text.ElideRight
                }

                TextInput {
                  id: pwdInput
                  anchors.left: parent.left
                  anchors.leftMargin: 10
                  anchors.right: parent.right
                  anchors.rightMargin: 10
                  anchors.verticalCenter: parent.verticalCenter
                  clip: true
                  echoMode: netItem.showPassword ? TextInput.Normal : TextInput.Password
                  color: Theme.label
                  selectionColor: Theme.accent
                  selectedTextColor: Theme.accentText
                  font.family: Theme.family
                  font.pixelSize: Theme.body
                  selectByMouse: true
                  onAccepted: pwdWrap.submitPassword()

                  Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Escape) {
                      pwdWrap.cancelPassword()
                      event.accepted = true
                    }
                  }
                }
              }

              PushButton {
                id: togglePwdBtn
                anchors.verticalCenter: parent.verticalCenter
                kind: "plain"
                text: netItem.showPassword ? app.t("wifi.hidePassword") : app.t("wifi.showPassword")
                onClicked: netItem.showPassword = !netItem.showPassword
              }

              PushButton {
                id: cancelPwdBtn
                anchors.verticalCenter: parent.verticalCenter
                text: app.t("wifi.cancel")
                onClicked: pwdWrap.cancelPassword()
              }

              PushButton {
                id: connectPwdBtn
                anchors.verticalCenter: parent.verticalCenter
                kind: "primary"
                text: app.t("wifi.connect")
                enabled: !app.system.wifiBusy && pwdInput.text.length > 0
                onClicked: pwdWrap.submitPassword()
              }
            }
          }
        }
      }
    }
  }
}
