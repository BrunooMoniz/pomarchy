import QtQuick

// Linha agrupada clicável com valor secundário à direita e chevron › para
// abrir subseções ou navegar para outra página dos Ajustes.
FormRow {
  id: row

  property string value: ""
  property bool showChevron: true

  clickable: true

  Label {
    visible: row.value !== ""
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    text: row.value
    color: Theme.secondary
    font.pixelSize: Theme.body
    elide: Text.ElideRight
    maximumLineCount: 1
    width: Math.min(implicitWidth, 180)
    horizontalAlignment: Text.AlignRight
  }

  Glyph {
    visible: row.showChevron
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    name: "chevronRight"
    size: 12
    weight: 2.4
    color: Theme.tertiary
  }
}
