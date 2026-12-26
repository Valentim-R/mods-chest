// Controle deslizante simples (sem QtQuick.Controls)
import QtQuick

Item {
    id: sl
    property real from: 0
    property real to: 100
    property real step: 1
    property real value: 0
    signal moved(real val)
    implicitHeight: 32
    activeFocusOnTab: true
    Keys.onLeftPressed: moved(Math.max(from, value - step))
    Keys.onRightPressed: moved(Math.min(to, value + step))
    readonly property real travel: Math.max(0, width - thumb.width)
    readonly property real pos: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0
    Rectangle {
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
        height: 6
        color: Theme.c.outlineVariant
        Rectangle { width: thumb.x + thumb.width / 2; height: parent.height; color: Theme.c.primary }
    }
    Item {
        id: thumb
        width: 22; height: 22
        x: Math.round(handle.pressed ? handle.dragX : sl.pos * sl.travel)
        anchors.verticalCenter: parent.verticalCenter
        Rectangle { x: 3; width: 16; height: 22; color: Theme.c.edge }
        Rectangle { y: 3; width: 22; height: 16; color: Theme.c.edge }
        Rectangle { x: 3; y: 3; width: 16; height: 16; color: Theme.c.surfaceBright }
        Rectangle { x: 3; y: 3; width: 13; height: 13; color: Theme.fromSystem ? Qt.tint(Theme.c.primary, Qt.rgba(1, 1, 1, .55)) : "#E5D6FF" }
        Rectangle { x: 6; y: 6; width: 10; height: 10; color: sl.activeFocus ? "white" : Theme.c.primary }
    }
    MouseArea {
        id: handle
        anchors.fill: parent
        preventStealing: true
        anchors.topMargin: -6; anchors.bottomMargin: -6
        cursorShape: Qt.PointingHandCursor
        property real grabOffset: 0
        property real dragX: 0

        // Enquanto o mouse está pressionado, o cursor guia a alça.
        // Só o valor enviado ao formulário é arredondado para o passo.
        function updatePosition(x) {
            if (sl.travel <= 0 || sl.to <= sl.from || sl.step <= 0) return
            dragX = Math.max(0, Math.min(sl.travel, x - grabOffset))
            const steps = Math.round(dragX * (sl.to - sl.from) / (sl.travel * sl.step))
            const next = Math.min(sl.to, sl.from + steps * sl.step)
            if (next !== sl.value) sl.moved(next)
        }
        onPressed: m => {
            sl.forceActiveFocus(Qt.MouseFocusReason)
            const start = sl.pos * sl.travel
            if (m.x >= Math.round(start) && m.x <= Math.round(start) + thumb.width) {
                grabOffset = m.x - start
                dragX = start
            } else {
                grabOffset = thumb.width / 2
                updatePosition(m.x)
            }
        }
        onPositionChanged: m => { if (pressed) updatePosition(m.x) }
    }
}
