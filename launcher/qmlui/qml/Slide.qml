// Controle deslizante simples (sem QtQuick.Controls)
import QtQuick

Item {
    id: sl
    property real from: 0
    property real to: 100
    property real step: 1
    property real value: 0
    signal moved(real val)
    height: 20
    readonly property real pos: Math.max(0, Math.min(1, (value - from) / Math.max(1, to - from)))
    Rectangle {
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
        height: 6; radius: 3
        color: Theme.c.outlineVariant
        Rectangle { width: parent.width * sl.pos; height: parent.height; radius: 3; color: Theme.c.primary }
    }
    Rectangle {
        x: sl.pos * (sl.width - width)
        anchors.verticalCenter: parent.verticalCenter
        width: 16; height: 16; radius: 8
        color: Theme.c.primary
        border.width: 3
        border.color: Theme.c.onPrimary
    }
    MouseArea {
        anchors.fill: parent
        anchors.margins: -6
        cursorShape: Qt.PointingHandCursor
        function at(x) {
            var p = Math.max(0, Math.min(1, (x - 6) / Math.max(1, sl.width)));
            var val = sl.from + p * (sl.to - sl.from);
            val = Math.round(val / sl.step) * sl.step;
            sl.moved(Math.max(sl.from, Math.min(sl.to, val)));
        }
        onPressed: (m) => at(m.x)
        onPositionChanged: (m) => { if (pressed) at(m.x) }
    }
}
