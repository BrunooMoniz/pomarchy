import QtQuick

// Sobre: marca Pomarchy OS, especificações reais do computador (SystemBridge),
// cópia rápida das especificações, créditos e página do projeto.
Page {
  id: page

  title: app.t("page.sobre")
  intro: app.t("intro.sobre")
  glyph: "leaf"
  tint: Theme.macGreen
  showHeader: false

  Rectangle {
    width: parent.width
    height: brand.implicitHeight + 52
    radius: Theme.groupRadius
    color: Theme.card
    border.width: 1
    border.color: Theme.cardStroke
    antialiasing: true

    Column {
      id: brand
      anchors.centerIn: parent
      spacing: 8

      IconTile {
        anchors.horizontalCenter: parent.horizontalCenter
        size: 88
        color: Theme.macGreen
        glyph: "leaf"
      }

      Item { width: 1; height: 4 }

      Label {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "Pomarchy OS"
        font.pixelSize: Theme.displayLarge
        font.weight: Font.Bold
      }

      Label {
        anchors.horizontalCenter: parent.horizontalCenter
        text: app.t("brand.subtitle")
        font.pixelSize: Theme.subtitle
      }

      Label {
        anchors.horizontalCenter: parent.horizontalCenter
        text: app.t("sobre.version", app.version)
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }
  }

  Group {
    title: app.t("sobre.thisComputer")

    FormRow {
      visible: app.system.machineModel !== ""
      glyph: "laptop"
      glyphColor: Theme.macBlue
      label: app.t("sobre.model")

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: app.system.machineModel
        color: Theme.secondary
      }
    }

    FormRow {
      visible: app.system.cpuModel !== ""
      glyph: "cpu"
      glyphColor: Theme.macGraphite
      label: app.t("sobre.processor")

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: app.system.cpuModel
        color: Theme.secondary
        elide: Text.ElideRight
        width: Math.min(implicitWidth, 320)
        horizontalAlignment: Text.AlignRight
      }
    }

    FormRow {
      visible: app.system.ramTotal !== ""
      label: app.t("sobre.memory")

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: app.system.ramTotal
        color: Theme.secondary
      }
    }

    FormRow {
      visible: String(app.system.diskSummary || "") !== ""
      label: app.t("sobre.storage")

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: String(app.system.diskSummary || "")
        color: Theme.secondary
        elide: Text.ElideRight
        width: Math.min(implicitWidth, 320)
        horizontalAlignment: Text.AlignRight
      }
    }

    FormRow {
      visible: app.system.omarchyVersion !== ""
      label: app.t("sobre.omarchy")

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: app.system.omarchyVersion
        color: Theme.secondary
      }
    }

    FormRow {
      visible: String(app.system.omarchyChannel || "") !== ""
      label: app.t("sobre.omarchyChannel")

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: String(app.system.omarchyChannel || "")
        color: Theme.secondary
      }
    }

    FormRow {
      visible: String(app.system.hyprlandVersion || "") !== ""
      label: app.t("sobre.hyprland")

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: String(app.system.hyprlandVersion || "")
        color: Theme.secondary
      }
    }

    FormRow {
      visible: app.system.kernelVersion !== ""
      label: app.t("sobre.kernel")

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: app.system.kernelVersion
        color: Theme.secondary
      }
    }

    FormRow {
      label: app.t("sobre.copySpecsLabel")
      description: app.t("sobre.copySpecsHint")

      PushButton {
        glyph: app.system.specsCopied ? "check" : ""
        kind: app.system.specsCopied ? "primary" : "normal"
        text: app.system.specsCopied ? app.t("sobre.copied") : app.t("sobre.copySpecs")
        onClicked: app.system.copySpecs()
      }
    }
  }

  Group {
    title: app.t("sobre.credits")

    FormRow {
      label: app.t("sobre.madeBy", app.author)
    }
    FormRow {
      label: app.t("sobre.builtOn")
    }
    FormRow {
      label: app.t("sobre.license")
    }
  }

  Group {
    FormRow {
      label: app.t("sobre.project")
      description: app.projectUrl
      glyph: "external"
      glyphColor: Theme.macBlue

      PushButton {
        text: app.t("sobre.open")
        onClicked: app.openProject()
      }
    }
  }
}
