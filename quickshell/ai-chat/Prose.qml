import QtQuick
import "style/style.mjs" as Style

// The one element here that draws markup: the HTML that markdown.mjs and
// highlight.mjs build, in which every character of a reply is escaped. Its
// text can be selected; what is copied goes through the controller, because
// Qt's own clipboard is gone once the sidebar has exited.
TextEdit {
    id: prose
    required property var panel
    property string html: ""
    property real leading: 1.3
    text: "<div style=\"line-height:" + Math.round(leading * 100) + "%\">" + html + "</div>"
    textFormat: TextEdit.RichText
    readOnly: true
    selectByMouse: true
    persistentSelection: false
    wrapMode: TextEdit.Wrap
    color: panel.foreground
    selectionColor: panel.accent
    selectedTextColor: panel.accentInk
    font.family: panel.textFont
    font.pixelSize: panel.px(Style.text.reading)
    onLinkActivated: url => panel.controller.openLink(url)
    onLinkHovered: url => panel.hoveredLink = url
    Keys.onPressed: event => {
        if (event.matches(StandardKey.Copy)) { panel.controller.copy(panel.plain(selectedText)); event.accepted = true; }
    }
    HoverHandler { cursorShape: prose.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor }
}
