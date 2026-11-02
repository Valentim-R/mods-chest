// "Capa" de instância: degradê da cor do tema + grade sutil + ícone do Prism no meio.
import QtQuick

Rectangle {
    id: cover
    property color from: Theme.c.primaryContainer
    property color to: Theme.c.primary
    property string iconKey: ""
    property int iconSize: 64
    radius: 8
    clip: true
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: cover.from }
        GradientStop { position: 1.0; color: Qt.tint(cover.from, Qt.rgba(cover.to.r, cover.to.g, cover.to.b, 0.62)) }
    }
    // grade quadriculada do protótipo
    Canvas {
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.fillStyle = "rgba(0,0,0,0.13)";
            for (var y = 0; y < height; y += 16) ctx.fillRect(0, y, width, 8);
            for (var x = 0; x < width; x += 16) ctx.fillRect(x, 0, 8, height);
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }
    Image {
        visible: cover.iconKey !== ""
        anchors.centerIn: parent
        width: cover.iconSize; height: cover.iconSize
        sourceSize: Qt.size(cover.iconSize * 2, cover.iconSize * 2)
        source: cover.iconKey !== "" ? "image://instanceicon/" + cover.iconKey : ""
        smooth: false
        fillMode: Image.PreserveAspectFit
    }
}
