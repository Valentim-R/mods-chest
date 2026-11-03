// Barra de rolagem fina pra qualquer Flickable/ListView/GridView (arrastável)
import QtQuick

Item {
    id: sb
    property Flickable target
    anchors { right: target ? target.right : undefined; top: target ? target.top : undefined; bottom: target ? target.bottom : undefined }
    width: 8
    visible: target && target.contentHeight > target.height + 1
    readonly property real ratio: target ? Math.min(1, target.height / Math.max(1, target.contentHeight)) : 1
    Rectangle {
        id: thumb
        x: 2
        width: ma.containsMouse || ma.pressed ? 6 : 4
        radius: 3
        height: Math.max(28, sb.height * sb.ratio)
        y: sb.target ? (sb.height - height) * Math.min(1, Math.max(0, (sb.target.contentY - sb.target.originY) / Math.max(1, sb.target.contentHeight - sb.target.height))) : 0
        color: ma.pressed ? Theme.c.outline : Theme.c.outlineVariant
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        property real grab: 0
        onPressed: (m) => { grab = m.y - thumb.y; if (grab < 0 || grab > thumb.height) grab = thumb.height / 2; move(m.y); }
        onPositionChanged: (m) => { if (pressed) move(m.y) }
        function move(y) {
            var t = sb.target;
            var p = Math.min(1, Math.max(0, (y - grab) / Math.max(1, sb.height - thumb.height)));
            t.contentY = t.originY + p * (t.contentHeight - t.height);
        }
    }
}
