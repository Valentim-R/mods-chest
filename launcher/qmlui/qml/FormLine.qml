// Linha de formulário: rótulo + dica à esquerda, conteúdo à direita (mesmo visual da aba Configurações da instância)
import QtQuick

Item {
    id: line
    property string label
    property string hint
    property bool showDivider: true
    property bool alignRight: false
    readonly property int inset: alignRight && !stacked ? 41 : 20
    readonly property bool stacked: width < 854
    property int labelWidth: stacked ? width - 36 : 272
    default property alias content: box.data
    width: parent ? parent.width : 0
    height: (stacked ? labelCol.implicitHeight + 12 + box.childrenRect.height : Math.max(labelCol.implicitHeight, box.childrenRect.height)) + 48
    PixelBox { anchors.fill: parent; anchors.bottomMargin: 8; px: 4 }
    Column {
        id: labelCol
        x: 20; y: 20
        width: line.labelWidth - 20
        spacing: 4
        T { width: parent.width; text: line.label; font.weight: Font.DemiBold; font.pixelSize: 16; wrapMode: Text.WordWrap; elide: Text.ElideNone }
        T { width: parent.width; visible: !!line.hint; text: line.hint; font.pixelSize: 14; color: Theme.c.onSurfaceVariant; wrapMode: Text.WordWrap; elide: Text.ElideNone }
    }
    Item {
        id: box
        width: line.width - (line.stacked ? 20 : line.labelWidth + 20) - line.inset
        x: line.width - line.inset - (line.alignRight ? childrenRect.width : width)
        y: line.stacked ? labelCol.y + labelCol.height + 12 : line.alignRight ? Math.round((line.height - 8 - height) / 2) : 20
        height: childrenRect.height
    }
}
