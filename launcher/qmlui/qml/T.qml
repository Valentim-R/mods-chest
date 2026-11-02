// Texto padrão da interface nova (fonte e cor do tema)
import QtQuick

Text {
    color: Theme.c.onSurface
    font.family: Theme.font
    font.pixelSize: 13
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
