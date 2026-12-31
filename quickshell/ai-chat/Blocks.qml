pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "markdown.mjs" as Markdown
import "highlight.mjs" as Highlight
import "style/style.mjs" as Style

// A reply, block by block. While one streams in only the last block changes,
// so the list is synchronised in place: the rest is not laid out again and
// keeps its selection.
Column {
    id: blocks
    required property var panel
    property string source: ""
    readonly property var look: ({ mono: panel.monoFont, codeBackground: panel.hex(panel.mix(0.16)), accent: panel.hex(panel.linkColor) })
    readonly property var colors: ({ comment: panel.hex(panel.mix(0.58)), string: panel.hex(panel.green), number: panel.hex(panel.yellow),
        keyword: panel.hex(panel.linkColor), name: panel.hex(panel.blue) })

    function sync() {
        const list = Markdown.parse(source, look);
        for (let i = 0; i < list.length; i++) {
            const kind = list[i].kind, before = i ? list[i - 1].kind : "";
            const gap = !i ? 0 : kind === "item" && before === "item" ? 5 : kind === "heading" ? 18 : before === "heading" ? 7 : 11;
            const row = { json: JSON.stringify(list[i]), kind: kind, gap: gap };
            if (i >= rows.count) rows.append(row);
            else if (rows.get(i).json !== row.json || rows.get(i).gap !== gap) rows.set(i, row);
        }
        if (rows.count > list.length) rows.remove(list.length, rows.count - list.length);
    }
    onSourceChanged: sync()
    onLookChanged: sync()
    Component.onCompleted: sync()
    ListModel { id: rows }

    Repeater {
        objectName: "blocks"
        model: rows
        Item {
            id: row
            required property string json
            required property string kind
            required property int gap
            readonly property var block: JSON.parse(json)
            readonly property int inset: (block.depth || 0) * blocks.panel.px(20)
            width: blocks.width
            height: body.height + blocks.panel.px(gap)
            Loader {
                id: body
                y: blocks.panel.px(row.gap)
                x: row.inset
                width: row.width - row.inset
                sourceComponent: row.kind === "code" ? code : row.kind === "table" ? table : row.kind === "rule" ? rule : words
            }
            Component {
                id: words
                Item {
                    implicitHeight: text.implicitHeight
                    // A list item's mark hangs in the indent.
                    Text {
                        visible: row.kind === "item"
                        anchors.right: parent.left
                        anchors.rightMargin: blocks.panel.px(7)
                        text: row.block.marker || ""
                        textFormat: Text.PlainText
                        color: blocks.panel.dim
                        font: text.font
                        lineHeight: 1.3
                    }
                    Rectangle {
                        visible: row.kind === "quote"
                        width: blocks.panel.px(3)
                        height: parent.height
                        radius: width / 2
                        color: blocks.panel.tone(0.25)
                    }
                    Prose {
                        id: text
                        panel: blocks.panel
                        x: row.kind === "quote" ? blocks.panel.px(14) : 0
                        width: parent.width - x
                        html: row.block.html || ""
                        color: row.kind === "quote" ? blocks.panel.dim : blocks.panel.foreground
                        font.pixelSize: blocks.panel.px(row.kind !== "heading" ? Style.text.reading : row.block.level === 1 ? Style.text.heading : Style.text.title)
                        font.weight: row.kind === "heading" ? Font.DemiBold : Font.Normal
                    }
                }
            }
            Component {
                id: rule
                Rectangle { implicitHeight: 1; color: blocks.panel.tone(0.16) }
            }
            Component {
                id: code
                Rectangle {
                    implicitHeight: bar.height + flick.height
                    radius: blocks.panel.px(Style.radius.group)
                    color: blocks.panel.well
                    border.width: 1
                    border.color: blocks.panel.tone(0.12)
                    Item {
                        id: bar
                        width: parent.width
                        height: blocks.panel.px(32)
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            x: blocks.panel.px(13)
                            text: row.block.lang || "text"
                            textFormat: Text.PlainText
                            color: blocks.panel.dim
                            font.family: blocks.panel.monoFont
                            font.pixelSize: blocks.panel.px(Style.text.small)
                        }
                        CopyButton {
                            objectName: "copyCode"
                            panel: blocks.panel
                            name: "Copy this code"
                            anchors.right: parent.right
                            anchors.rightMargin: blocks.panel.px(3)
                            anchors.verticalCenter: parent.verticalCenter
                            what: row.block.code
                        }
                    }
                    Flickable {
                        id: flick
                        y: bar.height
                        width: parent.width
                        height: source.implicitHeight + blocks.panel.px(overflows ? 20 : 12)
                        readonly property bool overflows: contentWidth > width
                        contentWidth: source.implicitWidth + blocks.panel.px(26)
                        clip: true
                        // A drag selects text; the wheel and the bar scroll.
                        acceptedButtons: Qt.NoButton
                        flickableDirection: Flickable.HorizontalFlick
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.horizontal: ScrollBar {
                            policy: flick.overflows ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                            contentItem: Rectangle { implicitHeight: blocks.panel.px(4); radius: height / 2; color: blocks.panel.tone(0.25) }
                        }
                        Prose {
                            id: source
                            objectName: "code"
                            panel: blocks.panel
                            x: blocks.panel.px(13)
                            html: "<pre>" + Highlight.highlight(row.block.code, row.block.lang, blocks.colors) + "</pre>"
                            wrapMode: TextEdit.NoWrap
                            font.family: blocks.panel.monoFont
                            font.pixelSize: blocks.panel.px(Style.text.body)
                        }
                    }
                }
            }
            Component {
                id: table
                GridLayout {
                    id: grid
                    columns: row.block.columns || 1
                    columnSpacing: 0
                    rowSpacing: 0
                    Repeater {
                        model: (row.block.rows || []).reduce((all, cells) => all.concat(cells), [])
                        Item {
                            id: cell
                            required property string modelData
                            required property int index
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: cellText.implicitWidth + blocks.panel.px(16)
                            Layout.minimumWidth: Math.min(cellText.implicitWidth + blocks.panel.px(16), blocks.panel.px(56))
                            implicitHeight: cellText.implicitHeight + blocks.panel.px(13)
                            Prose {
                                id: cellText
                                panel: blocks.panel
                                y: blocks.panel.px(6)
                                width: parent.width - blocks.panel.px(16)
                                html: cell.modelData
                                font.pixelSize: blocks.panel.px(Style.text.body)
                                font.weight: cell.index < grid.columns ? Font.DemiBold : Font.Normal
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 1
                                color: blocks.panel.tone(cell.index < grid.columns ? 0.25 : 0.12)
                            }
                        }
                    }
                }
            }
        }
    }
}
