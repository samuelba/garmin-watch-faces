import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

class FaceView extends WatchUi.WatchFace {
    const MAINTENANCE_SECONDS = 900;

    hidden var _geo as Geometry?;
    hidden var _fonts as Fonts?;
    hidden var _lines as Array<Array<Number>> = [] as Array<Array<Number>>;
    hidden var _settings as Settings;
    hidden var _partialAllowed as Boolean = true;
    hidden var _lastMaintenance as Number = 0;
    hidden var _liveText as Array<String?> = [] as Array<String?>;
    hidden var _sleeping as Boolean = false;

    function initialize() {
        WatchFace.initialize();
        _settings = new Settings();
        WeatherRepo.load();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        var geo = new Geometry(dc.getWidth(), dc.getHeight());
        _geo = geo;
        _lines = geo.dividers();
        _fonts = new Fonts();
    }

    function reloadSettings() as Void {
        _settings = new Settings();
        _partialAllowed = true;
        WeatherRepo.syncSchedule(_settings.wxAuto, _settings.wxInterval);
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var geo = _geo;
        var fonts = _fonts;
        if (geo == null || fonts == null) {
            return;
        }
        if (dc has :clearClip) {
            dc.clearClip();
        }
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var s = _settings;
        var now = Time.now();
        maintain(now.value());

        var ctx = new FieldCtx(now, s);
        ctx.secondsFrozen = _sleeping && !liveSeconds();
        Renderer.clear(dc, s.colors[Settings.BG]);
        Renderer.decor(dc, geo, s, _lines);
        Renderer.gauge(dc, geo, s, Fields.gauge(s.gaugeLeft, ctx), true);
        Renderer.gauge(dc, geo, s, Fields.gauge(s.gaugeRight, ctx), false);

        var clock = System.getClockTime();
        Renderer.time(dc, geo, s, fonts, displayHour(clock.hour, ctx.device().is24Hour), clock.min);

        for (var i = 0; i < s.slots.size(); i++) {
            Renderer.slot(dc, geo, s, fonts, i, Fields.value(s.slots[i], ctx));
        }
        _liveText = new Array<String?>[s.liveSlots.size()];
        for (var k = 0; k < s.liveSlots.size(); k++) {
            _liveText[k] = Fields.liveText(s.slots[s.liveSlots[k]]);
        }
    }

    function onPowerBudgetExceeded() as Void {
        _partialAllowed = false;
    }

    hidden function liveSeconds() as Boolean {
        return false;
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        WatchUi.requestUpdate();
    }

    private function maintain(nowSec as Number) as Void {
        if (nowSec - _lastMaintenance < MAINTENANCE_SECONDS) {
            return;
        }
        _lastMaintenance = nowSec;
        WeatherRepo.refreshPosition();
        WeatherRepo.syncSchedule(_settings.wxAuto, _settings.wxInterval);
    }

    static function displayHour(hour as Number, is24 as Boolean) as Number {
        if (is24) {
            return hour;
        }
        var h = hour % 12;
        return h == 0 ? 12 : h;
    }
}

//! Only used with "Live seconds/HR" on: defining onPartialUpdate makes the system wake the face every second.
class LiveFaceView extends FaceView {
    function initialize() {
        FaceView.initialize();
    }

    hidden function liveSeconds() as Boolean {
        return _partialAllowed;
    }

    //! Redraws only the changed values of live slots (seconds, heart rate) while the watch sleeps.
    function onPartialUpdate(dc as Graphics.Dc) as Void {
        var geo = _geo;
        var fonts = _fonts;
        var s = _settings;
        if (!_partialAllowed || geo == null || fonts == null || _liveText.size() != s.liveSlots.size()) {
            return;
        }
        for (var k = 0; k < s.liveSlots.size(); k++) {
            var i = s.liveSlots[k];
            var text = Fields.liveText(s.slots[i]) as String;
            if (text.equals(_liveText[k])) {
                continue;
            }
            _liveText[k] = text;
            var b = geo.valueBounds(i);
            dc.setClip(b[0], b[1], b[2], b[3]);
            dc.setColor(s.colors[Settings.BG], s.colors[Settings.BG]);
            dc.fillRectangle(b[0], b[1], b[2], b[3]);
            redrawCrossingLines(dc, b);
            if (geo.isInline(i)) {
                Renderer.slot(dc, geo, s, fonts, i, Fields.value(s.slots[i], new FieldCtx(Time.now(), s)));
            } else {
                dc.setColor(s.colors[Settings.VALUE], Graphics.COLOR_TRANSPARENT);
                dc.drawText(geo.slotX[i], geo.valueY[i], fonts.value, text, Renderer.CENTER);
            }
        }
        dc.clearClip();
    }

    hidden function redrawCrossingLines(dc as Graphics.Dc, box as Array<Number>) as Void {
        if (!_settings.dividers) {
            return;
        }
        dc.setColor(_settings.colors[Settings.LINE], Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Renderer.DIVIDER_PEN);
        for (var j = 0; j < _lines.size(); j++) {
            var l = _lines[j];
            if (Geometry.overlaps(box, l)) {
                dc.drawLine(l[0], l[1], l[2], l[3]);
            }
        }
    }
}

class FaceDelegate extends WatchUi.WatchFaceDelegate {
    hidden var _view as FaceView;

    function initialize(view as FaceView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPowerBudgetExceeded(info as WatchUi.WatchFacePowerInfo) as Void {
        _view.onPowerBudgetExceeded();
    }
}
