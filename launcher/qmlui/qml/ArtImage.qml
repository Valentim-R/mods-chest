// Arte da internet (galeria/captura) preenchendo a área (corte, sem esticar torto).
// Se a imagem for menor que a área, NÃO amplia borrando: mostra no tamanho real, centralizada, sobre fundo liso.
import QtQuick
import QtQuick.Window

Item {
    id: art
    property string source: ""
    property color base: Theme.c.surfaceContainerHigh
    readonly property bool ready: img.status === Image.Ready
    readonly property bool small: ready && (img.implicitWidth < width * Screen.devicePixelRatio * 0.7 || img.implicitHeight < height * Screen.devicePixelRatio * 0.7)
    clip: true

    Rectangle { anchors.fill: parent; color: art.base; visible: !art.ready || art.small }
    Image {
        id: img
        anchors.fill: parent
        source: art.source
        asynchronous: true
        cache: true
        // decodifica só o necessário pra tela (economiza memória; nunca aumenta)
        sourceSize: Qt.size(Math.ceil(art.width * Screen.devicePixelRatio), Math.ceil(art.height * Screen.devicePixelRatio))
        fillMode: art.small ? Image.Pad : Image.PreserveAspectCrop
        smooth: true
        mipmap: !art.small
        opacity: art.ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220 } }
    }
}
