// Capa de instância: arte real do modpack ocupando tudo; senão degradê liso do tema + ícone nítido.
import QtQuick
import QtQuick.Effects

Rectangle {
    id: cover
    property color from: Theme.c.primaryContainer
    property color to: Theme.c.primary
    property string iconKey: ""
    property string art: ""
    property int iconSize: 96
    property bool ring: false          // contorno de "selecionada"
    radius: 8
    gradient: Gradient {
        GradientStop { position: 0.0; color: Qt.tint(cover.from, Qt.rgba(cover.to.r, cover.to.g, cover.to.b, 0.28)) }
        GradientStop { position: 1.0; color: Qt.tint(Theme.c.surfaceContainerLow, Qt.rgba(cover.from.r, cover.from.g, cover.from.b, 0.55)) }
    }

    // arte do modpack, com cantos arredondados (camada + máscara)
    Item {
        id: artBox
        anchors.fill: parent
        visible: artImg.ok
        // no renderizador por software (PC/VM sem placa de vídeo) não tem efeito: fica com canto reto
        layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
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
            source: cover.art
            fillMode: Image.PreserveAspectCrop
            smooth: true
            mipmap: true
            asynchronous: true
        }
    }
    Item {
        id: roundMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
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
