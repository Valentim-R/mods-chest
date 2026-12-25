// Arte da internet (galeria/captura) preenchendo a área (corte, sem esticar torto).
// Se a imagem for menor que a área, NÃO amplia borrando: mostra no tamanho real, centralizada, sobre fundo liso.
import QtQuick
import QtQuick.Window

Item {
    id: art
    property string source: ""
    property color base: Theme.c.surfaceContainerHigh
    readonly property bool ready: img.status === Image.Ready
    // medido uma vez quando a imagem chega (evita laço de binding com o tamanho)
    property bool small: false
    clip: true

    Rectangle { anchors.fill: parent; color: art.base; visible: art.small }
    Image {
        id: img
        anchors.fill: parent
        source: art.visible ? art.source : ""
        asynchronous: true
        cache: false
        // decodifica só o necessário pra tela (economiza memória; nunca aumenta)
        sourceSize: Qt.size(Math.ceil(art.width * Screen.devicePixelRatio), Math.ceil(art.height * Screen.devicePixelRatio))
        fillMode: art.small ? Image.Pad : Image.PreserveAspectCrop
        smooth: true
        mipmap: !art.small
        onStatusChanged: if (status === Image.Ready) art.small = implicitWidth < art.width * Screen.devicePixelRatio * 0.7 || implicitHeight < art.height * Screen.devicePixelRatio * 0.7
        opacity: art.ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220 } }
    }
}
