// Escolher ícone da instância (ícones do Prism + os importados), dentro da janela
import QtQuick

Modal {
    id: ip
    property string current: ""
    signal picked(string key)
    title: "Escolher ícone"
    cardWidth: 560
    Item {
        width: parent.width
        height: fl.height
        Flickable {
            id: fl
            width: parent.width
            height: Math.min(grid.implicitHeight, 330)
            contentHeight: grid.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Flow {
                id: grid
                width: fl.width - 12
                spacing: 6
                Repeater {
                    model: ip.open ? Actions.icons : []
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool chosen: modelData.key === ip.current
                        width: 56; height: 56
                        radius: 0
                        color: chosen ? Theme.c.primaryContainer : (ma.containsMouse ? Theme.c.surfaceContainerHighest : Theme.c.surfaceContainer)
                        border.width: chosen ? 2 : 0
                        border.color: Theme.c.primary
                        PackIcon { anchors.centerIn: parent; width: 40; height: 40; radius: 0; source: "image://instanceicon/" + modelData.key; name: modelData.name }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { ip.picked(modelData.key); ip.hide(); } }
                    }
                }
            }
        }
        Scroll { target: fl }
    }
    buttons: [
        Btn { text: "Importar imagem..."; onClicked: { var k = Actions.importIcon(); if (k) { ip.picked(k); ip.hide(); } } },
        Btn { text: "Fechar"; onClicked: ip.hide() }
    ]
}
