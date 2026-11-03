// Cartão de modpack na tela Descobrir: arte em cima, logo, nome, resumo e números.
import QtQuick
import PrismFork

Item {
    id: card
    property var d: ({})          // linha do SearchModel
    property var pal: [Theme.c.primaryContainer, Theme.c.primary]
    readonly property bool hot: ma.containsMouse
    signal open()

    Rectangle {
        id: bg
        anchors { fill: parent; rightMargin: 14; bottomMargin: 14 }
        radius: 12
        color: card.hot ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer
        border.width: card.hot ? 1 : 0
        border.color: Theme.c.outlineVariant
        clip: true
        Behavior on color { ColorAnimation { duration: 150 } }

        // arte (galeria) ou degradê liso com a logo grande
        Item {
            id: artBox
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: Math.round(width * 0.5)
            SmoothGradient {
                anchors.fill: parent
                visible: !art.ready
                horizontal: true
                stops: [[0.0, Qt.tint(Theme.c.surfaceContainerLow, Qt.rgba(card.pal[0].r, card.pal[0].g, card.pal[0].b, 0.85))],
                        [1.0, Qt.tint(Theme.c.surfaceContainer, Qt.rgba(card.pal[1].r, card.pal[1].g, card.pal[1].b, 0.20))]]
            }
            ArtImage {
                id: art
                anchors.fill: parent
                source: card.d.art || ""
                scale: card.hot ? 1.03 : 1
                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            }
            // emenda suave com o corpo do cartão (só embaixo)
            SmoothGradient {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 34
                visible: art.ready && !art.small
                stops: [[0.0, Qt.rgba(bg.color.r, bg.color.g, bg.color.b, 0)], [1.0, Qt.rgba(bg.color.r, bg.color.g, bg.color.b, 0.85)]]
            }
            Row {
                anchors { right: parent.right; top: parent.top; margins: 10 }
                spacing: 6
                Tag {
                    visible: !!card.d.installed
                    text: "instalado"
                    color: Theme.c.successContainer
                    fg: Theme.c.success
                }
            }
        }
        PackIcon {
            id: logo
            anchors { left: parent.left; leftMargin: 14; top: artBox.bottom; topMargin: -26 }
            width: 52; height: 52
            radius: 10
            source: card.d.icon || ""
            name: card.d.name || ""
            Rectangle { anchors.fill: parent; anchors.margins: -2; z: -1; radius: 12; color: bg.color }
        }
        Column {
            id: titleCol
            anchors { left: logo.right; leftMargin: 10; right: parent.right; rightMargin: 14; top: artBox.bottom; topMargin: 6 }
            spacing: 1
            T { width: parent.width; text: card.d.name || ""; font.bold: true; font.pixelSize: 14 }
            T { width: parent.width; text: card.d.author ? "por " + card.d.author : ""; font.pixelSize: 11; color: Theme.c.onSurfaceVariant }
        }
        T {
            id: summary
            anchors { left: parent.left; right: parent.right; top: titleCol.bottom; margins: 14; topMargin: 10 }
            text: card.d.summary || ""
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            font.pixelSize: 12
            lineHeight: 1.1
            color: Theme.c.onSurfaceVariant
        }
        Row {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14; bottomMargin: 12 }
            spacing: 6
            T {
                anchors.verticalCenter: parent.verticalCenter
                text: "↓ " + (card.d.downloadsText || "0")
                font.pixelSize: 11
                color: Theme.c.onSurface
            }
            T {
                anchors.verticalCenter: parent.verticalCenter
                visible: !!(card.d.mcVersions && card.d.mcVersions.length)
                text: "·  " + (card.d.mcVersions && card.d.mcVersions.length ? card.d.mcVersions[0] : "")
                font.pixelSize: 11
                color: Theme.c.onSurfaceVariant
            }
            Repeater {
                model: (card.d.loaders || []).slice(0, 2)
                delegate: Tag {
                    required property var modelData
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData
                }
            }
        }
    }
    MouseArea {
        id: ma
        anchors.fill: bg
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: card.open()
    }
}
