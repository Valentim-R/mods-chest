// Aba "Log": saída do jogo ao vivo (o mesmo log da tela antiga), com cores por nível.
import QtQuick
import PrismFork

Item {
    id: tab
    property InstanceExtras extras
    signal toast(string msg)
    property bool autoScroll: true

    Row {
        id: bar
        spacing: 8
        Btn { text: tab.extras && tab.extras.following ? "Pausar" : "Continuar"; onClicked: tab.extras.following = !tab.extras.following }
        Btn { primary: true; icon: "duplicar"; text: "Copiar tudo"; onClicked: { tab.extras.copyLog(); tab.toast("Log copiado."); } }
        Btn { text: "Limpar"; onClicked: tab.extras.clearLog() }
        Btn { text: "Pasta de logs"; onClicked: tab.extras.openLogsFolder() }
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: bar.bottom; topMargin: 10; bottom: parent.bottom }
        radius: 0; border.width: 3; border.color: Theme.c.outlineVariant
        color: Theme.c.surfaceContainerLow
        clip: true
        ListView {
            id: lv
            anchors { fill: parent; margins: 10 }
            model: tab.extras ? tab.extras.log : null
            boundsBehavior: Flickable.StopAtBounds
            readonly property bool follow: tab.autoScroll && !tab.Window.window?.renderPaused
            onCountChanged: if (follow) positionViewAtEnd()
            onFollowChanged: if (follow) positionViewAtEnd()
            onMovementEnded: tab.autoScroll = atYEnd
            delegate: Text {
                required property string line
                required property string level
                width: lv.width - 12
                text: line
                wrapMode: Text.WrapAnywhere
                textFormat: Text.PlainText
                font.family: Theme.font
                font.pixelSize: 11
                color: level === "error" ? Theme.c.error : level === "warn" ? Theme.c.tertiary : level === "launcher" ? Theme.c.primary : Theme.c.onSurfaceVariant
            }
        }
        Scroll { target: lv }
        T {
            anchors.centerIn: parent
            visible: !tab.extras || !tab.extras.hasLog || lv.count === 0
            text: "O log aparece aqui quando você der ▶ Jogar."
            color: Theme.c.onSurfaceVariant
            font.pixelSize: 12
        }
    }
}
