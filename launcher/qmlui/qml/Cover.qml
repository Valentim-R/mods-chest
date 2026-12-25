// Capa de instância: arte real do modpack ocupando tudo; senão degradê liso do tema + ícone nítido.
import QtQuick
import QtQuick.Effects
import PrismFork

Item {
    id: cover
    property color from: Theme.c.primaryContainer
    property color to: Theme.c.primary
    property string iconKey: ""
    property string art: ""
    property int iconSize: 96
    property bool ring: false          // contorno de "selecionada"
    property real radius: 8

    // degradê liso, calculado na resolução da tela com dither (sem faixas)
    SmoothGradient {
        anchors.fill: parent
        visible: !artImg.ok
        radius: cover.radius
        stops: [
            [0.0, Qt.tint(cover.from, Qt.rgba(cover.to.r, cover.to.g, cover.to.b, 0.22))],
            [1.0, Qt.tint(Theme.c.surfaceContainerLow, Qt.rgba(cover.from.r, cover.from.g, cover.from.b, 0.50))]
        ]
    }

    // arte do modpack, com cantos arredondados (camada + máscara)
    Item {
        id: artBox
        anchors.fill: parent
        visible: artImg.ok
        // no renderizador por software (PC/VM sem placa de vídeo) não tem efeito: fica com canto reto
        layer.enabled: cover.radius > 0 && artImg.ok && GraphicsInfo.api !== GraphicsInfo.Software
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: roundMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
        Image {
            id: artImg
            readonly property bool ok: cover.art !== "" && status === Image.Ready
            anchors.fill: parent
            source: cover.visible ? cover.art : ""
            fillMode: Image.PreserveAspectCrop
            smooth: !cover.art.startsWith("qrc:/qmlui/pixel/biomas/")
            mipmap: smooth
            asynchronous: true
        }
    }
    Item {
        id: roundMask
        anchors.fill: parent
        visible: false
        layer.enabled: artBox.layer.enabled
        Rectangle { anchors.fill: parent; radius: cover.radius; color: "black" }
    }
    Image {
        visible: !artImg.ok && cover.iconKey !== ""
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -8
        width: cover.iconSize; height: cover.iconSize
        source: cover.iconKey !== "" ? "image://instanceicon/" + cover.iconKey : ""
        smooth: false        // pixel art amplia sem borrar
        mipmap: false
        fillMode: Image.PreserveAspectFit
    }
    Rectangle {
        anchors.fill: parent
        radius: cover.radius
        color: "transparent"
        border.width: 2
        border.color: cover.ring ? Theme.c.primary : "transparent"
    }
}
