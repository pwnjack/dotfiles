import QtQuick
import QtQuick.Shapes
import "icons.mjs" as Icons

// A glyph drawn from its outline, not from an icon font: the login screen runs
// before anyone's fonts are there. The outlines are Material Design's, like the
// panels' glyphs.
Item {
    id: icon
    property string name: ""
    property color color: "white"
    property real size: 24
    width: size
    height: size
    Shape {
        width: 24
        height: 24
        scale: icon.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: icon.color
            fillRule: ShapePath.WindingFill
            PathSvg { path: Icons.PATHS[icon.name] || "" }
        }
    }
}
