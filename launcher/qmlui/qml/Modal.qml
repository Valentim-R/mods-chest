// Caixa de diálogo dentro da janela (sem véu por cima da tela): cartão sólido centralizado.
// Clique fora ou Esc fecha. Conteúdo vai como filhos; botões no rodapé via "buttons".
import QtQuick

FocusScope {
    id: m
    property string title: ""
    property string text: ""
    property int cardWidth: 460
    property bool open: false
    default property alias content: body.data
    property alias buttons: btnRow.data
    signal closed()
    anchors.fill: parent
    visible: opacity > 0
    opacity: open ? 1 : 0
    enabled: open
    z: 30
    Behavior on opacity { NumberAnimation { duration: 150 } }
    function show() { open = true; forceActiveFocus(); }
    function hide() { if (open) { open = false; closed(); } }
    Keys.onEscapePressed: hide()

    MouseArea { anchors.fill: parent; onClicked: m.hide(); hoverEnabled: true; acceptedButtons: Qt.AllButtons; onWheel: (w) => w.accepted = true }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: m.cardWidth
        height: col.implicitHeight + 40
        radius: 14
        color: Theme.c.surfaceContainerHigh
        border.width: 1
        border.color: Theme.c.outlineVariant
        transform: Translate { y: m.open ? 0 : 8; Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
        MouseArea { anchors.fill: parent }  // clique dentro não fecha
        Column {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
            spacing: 14
            T { width: parent.width; text: m.title; font.pixelSize: 16; font.bold: true; visible: m.title !== "" }
            T {
                width: parent.width
                visible: m.text !== ""
                text: m.text
                color: Theme.c.onSurfaceVariant
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
            Item {
                id: body
                width: parent.width
                height: childrenRect.height
                visible: children.length > 0 && childrenRect.height > 0
            }
            Row {
                id: btnRow
                anchors.right: parent.right
                spacing: 8
            }
        }
    }
}
