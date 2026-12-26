// Linha de resultado no "Baixar mods": ícone, nome, autor, resumo, downloads, estado (instalado/atualizar/na fila) e "+".
import QtQuick
import PrismFork

Rectangle {
    id: row
    property var d: ({})
    property bool selected: false
    signal picked()
    signal add()
    signal unqueue()

    height: 88
    radius: 0
    color: "transparent"
    PixelBox { anchors.fill: parent; tone: row.selected ? "selected" : "card"; hot: ma.containsMouse }
    Behavior on color { ColorAnimation { duration: 120 } }

    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: row.picked() }

    PackIcon {
        id: ic
        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
        width: 46; height: 46
        radius: 8
        source: row.d.icon || ""
        name: row.d.name || ""
    }
    Column {
        anchors { left: ic.right; leftMargin: 12; right: side.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 3
        Row {
            width: parent.width
            spacing: 8
            T { id: nm; width: Math.min(implicitWidth, parent.width - au.width - 8); text: row.d.name || ""; font.pixelSize: 16; font.weight: Font.DemiBold; color: row.selected ? Theme.c.onSecondaryContainer : Theme.c.onSurface }
            T { id: au; anchors.baseline: nm.baseline; text: row.d.author ? "por " + row.d.author : ""; font.pixelSize: 11; color: Theme.c.onSurfaceVariant; width: row.width > 525 ? Math.min(implicitWidth, 140) : 0 }
        }
        T { width: parent.width; text: row.d.summary || ""; font.pixelSize: 12; color: Theme.c.onSurfaceVariant }
        T {
            width: parent.width
            font.pixelSize: 11
            color: Theme.c.outline
            text: ["↓ " + (row.d.downloadsText || "0"), row.d.updated ? "atualizado " + row.d.updated : "", (row.d.categories || []).join(", ")].filter(function(x) { return x }).join("  ·  ")
        }
    }
    Row {
        id: side
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 8
        Tag {
            anchors.verticalCenter: parent.verticalCenter
            visible: !!row.d.installed && !row.d.hasUpdate
            text: "instalado"
            color: Theme.c.successContainer
            fg: Theme.c.success
        }
        Tag {
            anchors.verticalCenter: parent.verticalCenter
            visible: !!row.d.hasUpdate
            text: "atualização"
            color: Theme.c.tertiaryContainer
            fg: Theme.c.onTertiaryContainer
        }
        // + / na fila
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: !row.d.installed || row.d.hasUpdate || row.d.queued
            width: addT.implicitWidth + 26
            height: 44
            radius: 0
            color: "transparent"
            PixelBox {
                anchors.fill: parent
                tone: row.d.queued ? (addMa.containsMouse ? "danger" : "control") : row.d.hasUpdate ? "alternate" : "primary"
                hot: addMa.containsMouse; down: addMa.pressed
            }
            T {
                id: addT
                anchors.centerIn: parent
                font.pixelSize: 14
                font.weight: Font.DemiBold
                text: row.d.queued ? (addMa.containsMouse ? "Tirar" : "✓ Na fila") : (row.d.hasUpdate ? "Atualizar" : "+ Adicionar")
                color: row.d.queued ? (addMa.containsMouse ? Theme.c.onError : Theme.c.onControl)
                                    : row.d.hasUpdate ? Theme.c.onPrimary : Theme.c.onAction
            }
            MouseArea { id: addMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: row.d.queued ? row.unqueue() : row.add() }
        }
    }
}
