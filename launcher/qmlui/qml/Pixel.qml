// Imagem de pixel art ampliada em múltiplos inteiros, sem suavizar (skin, rosto, capa, QR code)
import QtQuick
import QtQuick.Window

Item {
    id: px
    property alias source: img.source
    property alias status: img.status
    // maior escala inteira que cabe na área (em pixels físicos, considerando o zoom da tela)
    readonly property real dpr: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1
    readonly property int scaleN: img.implicitWidth > 0
        ? Math.max(1, Math.floor(Math.min(width * dpr / img.implicitWidth, height * dpr / img.implicitHeight)))
        : 1
    Image {
        id: img
        anchors.centerIn: parent
        width: implicitWidth * px.scaleN / px.dpr
        height: implicitHeight * px.scaleN / px.dpr
        smooth: false
        mipmap: false
        cache: false
        asynchronous: false
        fillMode: Image.Stretch
    }
}
