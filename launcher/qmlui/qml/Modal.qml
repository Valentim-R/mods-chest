// Caixa de diálogo compartilhada pelas ações da instância e do launcher.
// Clique fora ou Esc fecha. Conteúdo vai como filhos; botões no rodapé via "buttons".
import QtQuick

FocusScope {
    id: m
    property string title: ""
    property string text: ""
    property int cardWidth: 500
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
    function show() { scroll.contentY = 0; open = true; forceActiveFocus(); }
    function hide() { if (open) { open = false; closed(); } }
    Keys.onEscapePressed: hide()

    Rectangle { anchors.fill: parent; color: "#88000000" }
    MouseArea { anchors.fill: parent; onClicked: m.hide(); hoverEnabled: true; acceptedButtons: Qt.AllButtons; onWheel: (w) => w.accepted = true }

    PixelBox {
        id: card
        anchors.centerIn: parent
        width: Math.min(m.width - 24, Math.max(m.cardWidth, btnRow.implicitWidth + 52))
        height: scroll.height + btnRow.height + 70
        px: 5
        transform: Translate { y: m.open ? 0 : 8; Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
        MouseArea { anchors.fill: parent }  // clique dentro não fecha
        Flickable {
            id: scroll
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 26 }
            height: Math.max(0, Math.min(col.implicitHeight, m.height - btnRow.height - 98))
            contentWidth: width
            contentHeight: col.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Column {
                id: col
                width: scroll.width
                spacing: 16
                PixelTitle { width: parent.width; text: m.title; font.pixelSize: 21; visible: m.title !== "" }
                T {
                    width: parent.width
                    visible: m.text !== ""
                    text: m.text
                    font.pixelSize: 16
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
            }
        }
        Scroll { target: scroll; visible: scroll.interactive; anchors.rightMargin: -10 }
        Row {
            id: btnRow
            anchors { right: parent.right; bottom: parent.bottom; margins: 26 }
            spacing: 8
        }
    }
}
