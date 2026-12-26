// Ícone de mod/pack: reduz com suavização; se for pequeno (pixel art), amplia sem borrar.
// Sem ícone: quadrado com a inicial do nome.
import QtQuick
import QtQuick.Window

Item {
    id: pi
    property string source: ""
    property string name: ""
    property real radius: 6
    implicitWidth: 36
    implicitHeight: 36

    Rectangle {
        anchors.fill: parent
        radius: pi.radius
        color: Theme.c.surfaceContainerHighest
        visible: img.status !== Image.Ready
        T {
            anchors.centerIn: parent
            text: pi.name ? pi.name.charAt(0).toUpperCase() : "?"
            font.pixelSize: Math.round(pi.height * 0.45)
            font.bold: true
            color: Theme.c.onSurfaceVariant
        }
    }
    Image {
        id: img
        anchors.fill: parent
        source: pi.visible ? pi.source : ""
        asynchronous: true
        cache: true
        fillMode: Image.PreserveAspectFit
        // imagem menor que a área = pixel art: amplia em blocos, sem borrar
        readonly property bool upscale: implicitWidth > 0 && implicitWidth < pi.width * Screen.devicePixelRatio
        smooth: !upscale
        mipmap: !upscale
        visible: status === Image.Ready
    }
}
