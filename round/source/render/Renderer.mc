import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

class Fonts {
    var timeSolid as Graphics.FontType;
    var timeOutline as Graphics.FontType;
    var value as Graphics.FontType;
    var small as Graphics.FontType;
    var icons as Graphics.FontType;

    function initialize() {
        timeSolid = WatchUi.loadResource(Rez.Fonts.TimeSolid) as Graphics.FontType;
        timeOutline = WatchUi.loadResource(Rez.Fonts.TimeOutline) as Graphics.FontType;
        value = WatchUi.loadResource(Rez.Fonts.Value) as Graphics.FontType;
        small = WatchUi.loadResource(Rez.Fonts.Small) as Graphics.FontType;
        icons = WatchUi.loadResource(Rez.Fonts.Icons) as Graphics.FontType;
    }
}

module Renderer {
    const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    const LEFT = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    const RIGHT = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;
    const SEGMENTS = 6;
    const SEGMENT_GAP = 4.0;
    const LEVEL_LOW = 0xFF0000;
    const LEVEL_MID = 0xFFAA00;
    const LEVEL_HIGH = 0x00FF00;

    function clear(dc as Graphics.Dc, color as Number) as Void {
        dc.setColor(color, color);
        dc.clear();
    }

    function decor(dc as Graphics.Dc, g as Geometry, s as Settings, lines as Array<Array<Number>>) as Void {
        dc.setColor(s.colors[Settings.LINE], Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        if (s.dividers) {
            for (var i = 0; i < lines.size(); i++) {
                var l = lines[i];
                dc.drawLine(l[0], l[1], l[2], l[3]);
            }
        }
        if (s.ticks) {
            for (var m = 0; m < 60; m++) {
                var a = Math.toRadians(m * 6);
                var inner = g.radius - (m % 5 == 0 ? 8 : 3);
                var sin = Math.sin(a);
                var cos = Math.cos(a);
                dc.drawLine(
                    g.cx + (inner * sin).toNumber(), g.cy - (inner * cos).toNumber(),
                    g.cx + (g.radius * sin).toNumber(), g.cy - (g.radius * cos).toNumber()
                );
            }
        }
    }

    function time(dc as Graphics.Dc, g as Geometry, s as Settings, f as Fonts, hour as Number, minute as Number) as Void {
        dc.setColor(s.colors[Settings.HOUR], Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.cx, g.hourY, s.hourOutline ? f.timeOutline : f.timeSolid, hour.format("%02d"), CENTER);
        dc.setColor(s.colors[Settings.MIN], Graphics.COLOR_TRANSPARENT);
        dc.drawText(g.cx, g.minY, s.minOutline ? f.timeOutline : f.timeSolid, minute.format("%02d"), CENTER);
    }

    function slot(dc as Graphics.Dc, g as Geometry, s as Settings, f as Fonts, i as Number, v as FieldValue?) as Void {
        if (v == null) {
            return;
        }
        var x = g.slotX[i];
        var valueColor = v.color != null ? v.color : s.colors[Settings.VALUE];
        var iconColor = v.color != null ? v.color : s.colors[Settings.ICON];
        var hasText = v.text.length() > 0;
        var icon = v.icon;

        if (g.isInline(i)) {
            var y = g.valueY[i];
            var iconW = icon != null ? dc.getTextWidthInPixels(icon, f.icons) + 3 : 0;
            var textW = dc.getTextWidthInPixels(v.text, f.value);
            var left = x - (iconW + textW) / 2;
            if (icon != null) {
                dc.setColor(iconColor, Graphics.COLOR_TRANSPARENT);
                dc.drawText(left, y, f.icons, icon, LEFT);
            }
            dc.setColor(valueColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(left + iconW, y, f.value, v.text, LEFT);
            badge(dc, f, v, left + iconW + textW + 2, y, valueColor, LEFT);
            return;
        }

        var iconY = g.iconY[i];
        var valueY = g.valueY[i];
        if (icon == null || !hasText) {
            var mid = (iconY + valueY) / 2;
            iconY = mid;
            valueY = mid;
        }
        if (icon != null) {
            dc.setColor(iconColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, iconY, f.icons, icon, CENTER);
        }
        if (hasText) {
            dc.setColor(valueColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, valueY, f.value, v.text, CENTER);
            var half = dc.getTextWidthInPixels(v.text, f.value) / 2 + 2;
            var inward = x > g.cx;
            badge(dc, f, v, inward ? x - half : x + half, valueY, valueColor, inward ? RIGHT : LEFT);
        }
    }

    //! Small superscript label next to a value, e.g. "CH" for MeteoSwiss data.
    function badge(dc as Graphics.Dc, f as Fonts, v as FieldValue, x as Number, y as Number, color as Number, justify as Number) as Void {
        if (v.badge != null) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y - 6, f.small, v.badge as String, justify);
        }
    }

    function gauge(dc as Graphics.Dc, g as Geometry, s as Settings, value as Array?, leftSide as Boolean) as Void {
        if (value == null) {
            return;
        }
        var fraction = value[0] as Float;
        var lit = litSegments(fraction, SEGMENTS);
        var litColor = s.gaugeLevel ? levelColor(fraction, value[1] as Boolean) : s.colors[Settings.GAUGE];
        var half = g.gaugeHalfAngle;
        var step = 2.0 * half / SEGMENTS;
        var inner = g.gaugeRadius - g.gaugePen / 2.0;
        var outer = inner + g.gaugePen;
        for (var i = 0; i < SEGMENTS; i++) {
            var a0 = -half + i * step + SEGMENT_GAP / 2.0;
            var a1 = a0 + step - SEGMENT_GAP;
            if (leftSide) {
                var t = 180 - a1;
                a1 = 180 - a0;
                a0 = t;
            }
            dc.setColor(i < lit ? litColor : s.colors[Settings.DIM], Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(arcBand(g.cx, g.cy, inner, outer, a0, a1));
        }
    }

    //! Polygon approximating a ring sector; angles in degrees, counter-clockwise from 3 o'clock.
    function arcBand(cx as Number, cy as Number, inner as Float, outer as Float, a0 as Float, a1 as Float) as Array<[Numeric, Numeric]> {
        var pts = [] as Array<[Numeric, Numeric]>;
        var steps = 3;
        for (var k = 0; k <= steps; k++) {
            var a = Math.toRadians(a0 + (a1 - a0) * k / steps);
            pts.add([cx + outer * Math.cos(a), cy - outer * Math.sin(a)]);
        }
        for (var k = steps; k >= 0; k--) {
            var a = Math.toRadians(a0 + (a1 - a0) * k / steps);
            pts.add([cx + inner * Math.cos(a), cy - inner * Math.sin(a)]);
        }
        return pts;
    }

    function litSegments(fraction as Float, segments as Number) as Number {
        if (fraction <= 0) {
            return 0;
        }
        var lit = Math.round(fraction * segments).toNumber();
        if (lit < 1) {
            return 1;
        }
        return lit > segments ? segments : lit;
    }

    function levelColor(fraction as Float, inverted as Boolean) as Number {
        var good = inverted ? 1.0 - fraction : fraction;
        if (good < 0.25) {
            return LEVEL_LOW;
        }
        return good < 0.5 ? LEVEL_MID : LEVEL_HIGH;
    }
}
