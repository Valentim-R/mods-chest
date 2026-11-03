// Linha de formulário: rótulo + dica à esquerda, conteúdo à direita (mesmo visual da aba Configurações da instância)
import QtQuick

Item {
    id: line
    property string label
    property string hint
    property bool showDivider: true
    property int labelWidth: 230
    default property alias content: box.data
    width: parent ? parent.width : 0
    height: Math.max(labelCol.implicitHeight, box.childrenRect.height) + 32
    Column {
        id: labelCol
        x: 0; y: 16
        width: line.labelWidth - 20
        spacing: 4
        T { width: parent.width; text: line.label; font.bold: true; wrapMode: Text.WordWrap; elide: Text.ElideNone }
        T { width: parent.width; visible: !!line.hint; text: line.hint; font.pixelSize: 11; color: Theme.c.onSurfaceVariant; wrapMode: Text.WordWrap; elide: Text.ElideNone }
    }
    Item {
        id: box
        x: line.labelWidth; y: 16
        width: line.width - line.labelWidth
        height: childrenRect.height
    }
    Rectangle {
        visible: line.showDivider
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 1
        color: Theme.c.surfaceContainerHigh
    }
}
