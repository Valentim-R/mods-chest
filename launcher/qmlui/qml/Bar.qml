// Barra de progresso fina. value 0..1; value < 0 = sem número (faixa andando).
import QtQuick

Rectangle {
    id: bar
    property real value: -1
    property color fill: Theme.c.primary
    implicitHeight: 6
    radius: height / 2
    color: Theme.c.surfaceContainerHighest
    clip: true

    Rectangle {
        visible: bar.value >= 0
        height: parent.height
        radius: parent.radius
        width: Math.max(height, parent.width * Math.min(1, bar.value))
        color: bar.fill
        Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
    }
    Rectangle {
        id: runner
        visible: bar.value < 0
        height: parent.height
        radius: parent.radius
        width: parent.width * 0.3
        color: bar.fill
        NumberAnimation on x {
            running: runner.visible && !bar.Window.window?.renderPaused
            loops: Animation.Infinite
            from: -runner.width
            to: bar.width
            duration: 1300
            easing.type: Easing.InOutQuad
        }
    }
}
