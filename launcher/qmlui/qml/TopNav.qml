// Topo das 4 telas principais (Biblioteca, Descobrir, Skins, Configurações): logo + abas, a atual sublinhada.
// Telas internas (página da instância, nova instância) usam o SubNav ("← Biblioteca").
import QtQuick

Row {
    id: nav
    property int current: 0
    signal goTab(int index)       // 0 Biblioteca, 1 Descobrir, 2 Skins, 3 Configurações
    signal logoClicked()
    spacing: 20
    height: 40
    T {
        anchors.verticalCenter: parent.verticalCenter
        text: Launcher.appName.toUpperCase()
        color: Theme.c.primary
        font.weight: Font.ExtraBold
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: nav.logoClicked() }
    }
    Repeater {
        model: ["Biblioteca", "Descobrir", "Skins", "Configurações"]
        delegate: Item {
            required property var modelData
            required property int index
            width: navT.implicitWidth
            height: 40
            T {
                id: navT
                anchors.verticalCenter: parent.verticalCenter
                text: modelData
                color: index === nav.current || navMa.containsMouse ? Theme.c.onSurface : Theme.c.onSurfaceVariant
            }
            Rectangle {
                visible: index === nav.current
                anchors { left: navT.left; right: navT.right; top: navT.bottom; topMargin: 3 }
                height: 2
                color: Theme.c.primary
            }
            MouseArea {
                id: navMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: nav.goTab(index)
            }
        }
    }
}
