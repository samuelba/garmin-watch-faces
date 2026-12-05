import Toybox.Lang;
import Toybox.Math;

//! Screen positions, designed on a 280 px round screen and scaled to the device.
class Geometry {
    // Slot order: Top, Top 2, Left 1-3, Right 1-3, Bottom.
    // Side slots sit in the middle of their divider sectors (50, 90 and 130 degrees).
    static const BASE_X = [0, 0, -82, -104, -82, 82, 104, 82, 0];
    static const BASE_VALUE_Y = [-115, -90, -79, -12, 79, -79, -12, 79, 111];
    static const BASE_ICON_Y = [-115, -90, -55, 12, 55, -55, 12, 55, 88];
    static const DIVIDER_ANGLES = [30, 70, 110, 150];

    var cx as Number;
    var cy as Number;
    var radius as Number;
    var slotX as Array<Number>;
    var valueY as Array<Number>;
    var iconY as Array<Number>;
    var hourY as Number;
    var minY as Number;
    var gaugeRadius as Number;
    var gaugeHalfAngle as Number = 38;
    var gaugePen as Number;
    var dividerInner as Number;
    var dividerOuter as Number;
    var slotHalfWidth as Number;
    var slotHalfHeight as Number;

    function initialize(width as Number, height as Number) {
        cx = width / 2;
        cy = height / 2;
        radius = (width < height ? width : height) / 2;
        var s = radius / 140.0;
        var n = BASE_X.size();
        slotX = new Array<Number>[n];
        valueY = new Array<Number>[n];
        iconY = new Array<Number>[n];
        for (var i = 0; i < n; i++) {
            slotX[i] = cx + scale(BASE_X[i], s);
            valueY[i] = cy + scale(BASE_VALUE_Y[i], s);
            iconY[i] = cy + scale(BASE_ICON_Y[i], s);
        }
        hourY = cy - scale(34, s);
        minY = cy + scale(34, s);
        gaugeRadius = scale(64, s);
        gaugePen = scale(6, s);
        dividerInner = scale(86, s);
        dividerOuter = scale(137, s);
        slotHalfWidth = scale(34, s);
        slotHalfHeight = scale(13, s);
    }

    function isInline(i as Number) as Boolean {
        return valueY[i] == iconY[i];
    }

    //! Bounding box [x, y, w, h] of slot i, used to clip per-second updates.
    function slotBounds(i as Number) as Array<Number> {
        var top = (valueY[i] < iconY[i] ? valueY[i] : iconY[i]) - slotHalfHeight;
        var bottom = (valueY[i] > iconY[i] ? valueY[i] : iconY[i]) + slotHalfHeight;
        return [slotX[i] - slotHalfWidth, top, 2 * slotHalfWidth, bottom - top];
    }

    //! Box [x, y, w, h] around the value text of slot i (whole slot for inline slots).
    function valueBounds(i as Number) as Array<Number> {
        if (isInline(i)) {
            var b = slotBounds(i);
            return [b[0] - slotHalfWidth / 2, b[1], b[2] + slotHalfWidth, b[3]];
        }
        return [slotX[i] - slotHalfWidth, valueY[i] - slotHalfHeight, 2 * slotHalfWidth, 2 * slotHalfHeight];
    }

    static function overlaps(box as Array<Number>, line as Array<Number>) as Boolean {
        var lx0 = line[0] < line[2] ? line[0] : line[2];
        var lx1 = line[0] < line[2] ? line[2] : line[0];
        var ly0 = line[1] < line[3] ? line[1] : line[3];
        var ly1 = line[1] < line[3] ? line[3] : line[1];
        return lx1 >= box[0] && lx0 <= box[0] + box[2] && ly1 >= box[1] && ly0 <= box[1] + box[3];
    }

    //! Divider endpoints [x1, y1, x2, y2] for both sides of the face.
    function dividers() as Array<Array<Number>> {
        var out = [] as Array<Array<Number>>;
        for (var i = 0; i < DIVIDER_ANGLES.size(); i++) {
            var a = Math.toRadians(DIVIDER_ANGLES[i]);
            var sin = Math.sin(a);
            var cos = Math.cos(a);
            for (var side = -1; side <= 1; side += 2) {
                out.add([
                    cx + Math.round(side * dividerInner * sin).toNumber(),
                    cy - Math.round(dividerInner * cos).toNumber(),
                    cx + Math.round(side * dividerOuter * sin).toNumber(),
                    cy - Math.round(dividerOuter * cos).toNumber()
                ]);
            }
        }
        return out;
    }

    static function scale(v as Number, s as Float) as Number {
        return Math.round(v * s).toNumber();
    }
}
