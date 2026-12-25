// Texto padrão da interface nova (fonte e cor do tema)
import QtQuick

Text {
    color: Theme.c.onSurface
    font.family: Theme.font
    property bool pageTitle: false
    readonly property bool compact: pageTitle && !!Window.window?.compactHeading
    y: pageTitle ? (compact ? 14 : 32) : 0
    font.pixelSize: pageTitle ? (compact ? 30 : 40) : 13
    font.weight: pageTitle ? Font.DemiBold : Font.Normal
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
