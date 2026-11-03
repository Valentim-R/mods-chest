// Escolha numa lista (sem QtQuick.Controls): botão com o valor atual; a lista abre por cima de tudo.
// options: [{ label, value }] ou lista de textos. Com muitas opções aparece um campo de busca.
import QtQuick
import QtQuick.Window

Rectangle {
    id: dd
    property var options: []
    property var value: ""
    property string label: ""           // texto antes do valor (ex.: "Versão")
    property string placeholder: "Todas"
    property int popupWidth: Math.max(width, 220)
    property bool searchable: options.length > 12
    readonly property bool open: pop.visible
    signal picked(var value)

    function labelOf(o) { return (o !== null && typeof o === "object") ? o.label : String(o) }
    function valueOf(o) { return (o !== null && typeof o === "object") ? o.value : o }
    readonly property string currentLabel: {
        for (var i = 0; i < options.length; i++)
            if (valueOf(options[i]) === value) return labelOf(options[i]);
        return placeholder;
    }

    implicitWidth: row.implicitWidth + 26
    implicitHeight: 34
    radius: 8
    color: ma.containsMouse || open ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer
    border.width: 1
    border.color: open ? Theme.c.primary : Theme.c.outlineVariant

    Row {
        id: row
        anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 6
        T { visible: dd.label !== ""; text: dd.label; color: Theme.c.onSurfaceVariant; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
        T {
            id: cur
            width: Math.min(implicitWidth, dd.width - 40 - (dd.label !== "" ? 60 : 0))
            text: dd.currentLabel
            font.pixelSize: 12
            color: dd.value === "" || dd.value === undefined ? Theme.c.onSurfaceVariant : Theme.c.onSurface
            anchors.verticalCenter: parent.verticalCenter
        }
        T { text: "▾"; color: Theme.c.onSurfaceVariant; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: dd.open ? pop.close() : pop.show()
    }

    // camada por cima da janela inteira (fecha clicando fora)
    Item {
        id: pop
        visible: false
        parent: dd.Window.window ? dd.Window.window.contentItem : dd
        anchors.fill: parent
        z: 1000
        function show() {
            filter.text = "";
            var p = dd.mapToItem(pop.parent, 0, 0);
            var h = Math.min(list.contentHeight + (dd.searchable ? 44 : 0) + 12, 360);
            box.x = Math.min(p.x, pop.parent.width - dd.popupWidth - 8);
            box.y = (p.y + dd.height + 6 + h > pop.parent.height - 8) ? Math.max(8, p.y - h - 6) : p.y + dd.height + 6;
            box.height = h;
            visible = true;
            if (dd.searchable) filter.forceActiveFocus();
            var idx = 0;
            for (var i = 0; i < dd.options.length; i++) if (dd.valueOf(dd.options[i]) === dd.value) idx = i;
            list.positionViewAtIndex(idx, ListView.Center);
        }
        function close() { visible = false }
        MouseArea { anchors.fill: parent; onClicked: pop.close(); onWheel: (w) => w.accepted = true }
        Keys.onEscapePressed: pop.close()

        Rectangle {
            id: box
            width: dd.popupWidth
            radius: 10
            color: Theme.c.surfaceContainerHigh
            border.color: Theme.c.outlineVariant
            MouseArea { anchors.fill: parent }   // não fecha clicando dentro
            Field {
                id: filter
                visible: dd.searchable
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
                height: 32
                placeholder: "Filtrar..."
                Keys.onEscapePressed: pop.close()
                onAccepted: if (list.count > 0) { dd.picked(dd.valueOf(list.model[0])); pop.close() }
            }
            ListView {
                id: list
                anchors { left: parent.left; right: parent.right; top: dd.searchable ? filter.bottom : parent.top; bottom: parent.bottom; margins: 6 }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: {
                    var f = filter.text.toLowerCase();
                    if (!f) return dd.options;
                    return dd.options.filter(function(o) { return dd.labelOf(o).toLowerCase().indexOf(f) >= 0 });
                }
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool on: dd.valueOf(modelData) === dd.value
                    width: list.width
                    height: 30
                    radius: 6
                    color: itemMa.containsMouse ? Theme.c.surfaceContainerHighest : (on ? Theme.c.secondaryContainer : "transparent")
                    T {
                        anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        text: dd.labelOf(modelData)
                        font.pixelSize: 12
                        color: on ? Theme.c.onSecondaryContainer : Theme.c.onSurface
                    }
                    MouseArea {
                        id: itemMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { dd.picked(dd.valueOf(modelData)); pop.close(); }
                    }
                }
            }
            Scroll { target: list; anchors.rightMargin: 2 }
        }
    }
}
