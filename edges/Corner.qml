import QtQuick
import QtQuick.Shapes
import qs.config

Shape {
    id: root

    property bool flipX: false
    property bool flipY: false
    readonly property real r: Theme.frameRadius

    width: r
    height: r
    preferredRendererType: Shape.CurveRenderer
    transform: Scale {
        origin.x: root.r / 2
        origin.y: root.r / 2
        xScale: root.flipX ? -1 : 1
        yScale: root.flipY ? -1 : 1
    }

    ShapePath {
        fillColor: Theme.base
        strokeWidth: -1
        startX: 0
        startY: 0
        PathLine {
            x: root.r
            y: 0
        }
        PathArc {
            x: 0
            y: root.r
            radiusX: root.r
            radiusY: root.r
            direction: PathArc.Counterclockwise
        }
        PathLine {
            x: 0
            y: 0
        }
    }
}
