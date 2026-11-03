// Cartão de progresso das tarefas longas (criar/importar/copiar/exportar instância, skin, Java).
// Fica no canto de baixo, por cima de tudo, sem tampar a tela.
import QtQuick

Rectangle {
    id: card
    readonly property bool done: !Tasks.running && Tasks.result !== ""
    readonly property bool ok: Tasks.result === "ok"
    width: 380
    height: col.implicitHeight + 28
    radius: 12
    color: Theme.c.surfaceContainerHigh
    border.width: 1
    border.color: done ? (ok ? Theme.c.success : Theme.c.error) : Theme.c.outlineVariant
    opacity: Tasks.visible ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 200 } }
    transform: Translate { y: Tasks.visible ? 0 : 10; Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }

    // sucesso some sozinho; erro fica até a pessoa ler
    Timer { running: card.done && card.ok; interval: 6000; onTriggered: Tasks.dismiss() }
    MouseArea { anchors.fill: parent; hoverEnabled: true }  // não deixa o clique passar pra tela de trás

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
        spacing: 8
        Row {
            width: parent.width
            spacing: 8
            T {
                width: parent.width - (pct.visible ? pct.width + 8 : 0)
                text: Tasks.title
                font.bold: true
            }
            T {
                id: pct
                visible: Tasks.running && Tasks.progress >= 0
                text: Math.round(Tasks.progress * 100) + "%"
                color: Theme.c.primary
                font.bold: true
            }
        }
        // barra: com total conhecido enche; sem total, um trecho vai e volta
        Rectangle {
            width: parent.width
            height: 6
            radius: 3
            color: Theme.c.surfaceContainerHighest
            clip: true
            Rectangle {
                visible: !(Tasks.running && Tasks.progress < 0)
                height: parent.height
                radius: 3
                width: parent.width * (card.done ? 1 : Math.max(0, Tasks.progress))
                color: card.done ? (card.ok ? Theme.c.success : Theme.c.error) : Theme.c.primary
                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
            }
            Rectangle {
                id: sweep
                visible: Tasks.running && Tasks.progress < 0
                height: parent.height
                radius: 3
                width: parent.width * 0.3
                color: Theme.c.primary
                SequentialAnimation on x {
                    running: sweep.visible
                    loops: Animation.Infinite
                    NumberAnimation { from: -sweep.width; to: card.width - 28; duration: 1100; easing.type: Easing.InOutCubic }
                }
            }
        }
        T {
            width: parent.width
            text: card.done ? Tasks.message : Tasks.status
            color: card.done && !card.ok ? Theme.c.error : Theme.c.onSurfaceVariant
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            maximumLineCount: 6
        }
        T {
            width: parent.width
            visible: !card.done && Tasks.details !== ""
            text: Tasks.details
            color: Theme.c.outline
            font.pixelSize: 11
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Btn { visible: Tasks.running && Tasks.canAbort; text: "Cancelar"; onClicked: Tasks.abort() }
            Btn { visible: card.done; text: "OK"; primary: !card.ok; onClicked: Tasks.dismiss() }
        }
    }
}
