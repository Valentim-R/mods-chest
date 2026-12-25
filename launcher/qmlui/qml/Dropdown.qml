// Escolha numa lista (sem QtQuick.Controls): botão com o valor atual; a lista abre por cima de tudo.
// options: [{ label, value }] ou lista de textos. Com muitas opções aparece um campo de busca.
import QtQuick
import QtQuick.Window

Item {
    id: dd
    property bool customContent: false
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

    implicitWidth: cur.implicitWidth + 54 + (label ? prefix.implicitWidth + row.spacing : 0)
    implicitHeight: 44
    activeFocusOnTab: true
    Keys.onSpacePressed: pop.show()
    Keys.onReturnPressed: pop.show()

    PixelBox { anchors.fill: parent; tone: dd.open || dd.activeFocus ? "selected" : dd.customContent ? "field" : "support"; px: 4; hot: ma.containsMouse && !dd.open }

    Row {
        id: row
        visible: !dd.customContent
        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 6
        T { id: prefix; visible: dd.label !== ""; text: dd.label; color: Theme.c.onSurfaceVariant; font.pixelSize: 15; anchors.verticalCenter: parent.verticalCenter }
        T {
            id: cur
            width: Math.min(implicitWidth, dd.width - 54 - (dd.label ? prefix.implicitWidth + row.spacing : 0))
            text: dd.currentLabel
            font.pixelSize: 15
            color: dd.value === "" || dd.value === undefined ? Theme.c.onSurfaceVariant : Theme.c.onSurface
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    PixelIcon { name: "expandir-branco"; size: 16; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: dd.open ? pop.close() : pop.show()
    }

    onVisibleChanged: if (!visible) pop.close()
    onEnabledChanged: if (!enabled) pop.close()
    // camada por cima da janela inteira (fecha clicando fora)
    Item {
        id: pop
        visible: false
        parent: dd.Window.window ? dd.Window.window.contentItem : dd
        anchors.fill: parent
        z: 1000
        function show() {
            if (!dd.options.length) return
            filter.text = "";
            var p = dd.mapToItem(pop.parent, 0, 0);
            var h = Math.min(dd.options.length * 46 + (dd.searchable ? 52 : 0) + 16, 360);
            box.x = Math.max(8, Math.min(p.x, pop.parent.width - box.width - 8));
            box.y = (p.y + dd.height + 6 + h > pop.parent.height - 8) ? Math.max(8, p.y - h - 6) : p.y + dd.height + 6;
            box.height = h;
            visible = true;
            forceActiveFocus();
            if (dd.searchable) filter.forceActiveFocus();
            var idx = 0;
            for (var i = 0; i < dd.options.length; i++) if (dd.valueOf(dd.options[i]) === dd.value) idx = i;
            list.currentIndex = idx;
            list.positionViewAtIndex(idx, ListView.Center);
        }
        function close() { visible = false }
        MouseArea { anchors.fill: parent; onClicked: pop.close(); onWheel: (w) => w.accepted = true }
        Keys.onEscapePressed: pop.close()
        Keys.onDownPressed: list.incrementCurrentIndex()
        Keys.onUpPressed: list.decrementCurrentIndex()
        Keys.onReturnPressed: if (list.currentIndex >= 0) { dd.picked(dd.valueOf(list.model[list.currentIndex])); pop.close() }

        Item {
            id: box
            width: Math.min(dd.popupWidth, pop.width - 16)
            PixelBox { anchors.fill: parent; tone: "card"; px: 5 }
            MouseArea { anchors.fill: parent }   // não fecha clicando dentro
            Field {
                id: filter
                visible: dd.searchable
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                height: 44
                placeholder: "Filtrar..."
                Keys.onEscapePressed: pop.close()
                onAccepted: if (list.count > 0) { dd.picked(dd.valueOf(list.model[Math.max(0, list.currentIndex)])); pop.close() }
            }
            ListView {
                id: list
                anchors { left: parent.left; right: parent.right; top: dd.searchable ? filter.bottom : parent.top; bottom: parent.bottom; margins: 8 }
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
                    height: 46
                    color: on ? Theme.c.primaryContainer : (itemMa.containsMouse || ListView.isCurrentItem ? Theme.c.surfaceContainerHighest : "transparent")
                    Rectangle { visible: on; width: 3; height: parent.height; color: Theme.c.primary }
                    T {
                        anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        text: dd.labelOf(modelData)
                        font.pixelSize: 15
                        color: on ? Theme.c.onPrimaryContainer : Theme.c.onSurface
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
