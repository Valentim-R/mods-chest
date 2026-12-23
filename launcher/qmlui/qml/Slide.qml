// Controle deslizante simples (sem QtQuick.Controls)
import QtQuick

Item {
    id: sl
    property real from: 0
    property real to: 100
    property real step: 1
    property real value: 0
    signal moved(real val)
    property bool large: false
    height: large ? 32 : 20
    activeFocusOnTab: true
    Keys.onLeftPressed: moved(Math.max(from, value - step))
    Keys.onRightPressed: moved(Math.min(to, value + step))
    readonly property real pos: Math.max(0, Math.min(1, (value - from) / Math.max(1, to - from)))
    Rectangle {
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
        height: 6; radius: sl.large ? 0 : 3
        color: Theme.c.outlineVariant
        Rectangle { width: parent.width * sl.pos; height: parent.height; radius: parent.radius; color: Theme.c.primary }
    }
    Item {
        visible: sl.large
        width: 22; height: 22
        x: Math.round(sl.pos * (sl.width - width))
        anchors.verticalCenter: parent.verticalCenter
        Rectangle { x: 3; width: 16; height: 22; color: "#100B1F" }
        Rectangle { y: 3; width: 22; height: 16; color: "#100B1F" }
        Rectangle { x: 3; y: 3; width: 16; height: 16; color: "#705099" }
        Rectangle { x: 3; y: 3; width: 13; height: 13; color: "#E5D6FF" }
        Rectangle { x: 6; y: 6; width: 10; height: 10; color: sl.activeFocus ? "white" : Theme.c.primary }
    }
    Rectangle {
        visible: !sl.large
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
