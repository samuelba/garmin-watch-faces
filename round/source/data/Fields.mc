import Toybox.ActivityMonitor;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

//! Characters of the icon font (see tools/gen_fonts.py).
module Icons {
    const STEPS = "A";
    const HEART = "B";
    const BATTERY = "C";
    const NOTIFICATIONS = "D";
    const BLUETOOTH = "E";
    const BLUETOOTH_OFF = "F";
    const ALARM = "G";
    const SUNRISE = "H";
    const SUNSET = "I";
    const CALORIES = "J";
    const FLOORS = "K";
    const ACTIVE = "L";
    const BODY_BATTERY = "M";
    const STRESS = "N";
    const ALTITUDE = "O";
    const PRESSURE = "P";
    const DISTANCE = "Q";
    const RAIN = "S";
    const THERMOMETER = "T";
    const TIMER = "U";
}

module Fmt {
    const NONE = "--";

    function hm(hour as Number, minute as Number, is24 as Boolean) as String {
        var h = hour;
        if (!is24) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
        }
        return h.toString() + ":" + minute.format("%02d");
    }

    function temp(celsius as Number?, statute as Boolean) as String {
        return celsius == null ? NONE : tempValue(celsius, statute).toString() + "°";
    }

    function tempValue(celsius as Number, statute as Boolean) as Number {
        return statute ? Math.round(celsius * 9 / 5.0 + 32).toNumber() : celsius;
    }

    function distance(cm as Number, statute as Boolean) as String {
        var v = statute ? cm / 160934.4 : cm / 100000.0;
        return v.format("%.1f") + (statute ? "mi" : "km");
    }

    function altitude(meters as Float?, statute as Boolean) as String {
        if (meters == null) {
            return NONE;
        }
        return Math.round(statute ? meters * 3.28084 : meters).toNumber().toString() + (statute ? "ft" : "m");
    }

    function number(v) as String {
        return v == null ? NONE : v.toString();
    }

    function percent(v as Number?) as String {
        return v == null ? NONE : v.toString() + "%";
    }
}

//! Everything a field needs for one frame, with lazily fetched system info.
class FieldCtx {
    var now as Time.Moment;
    var nowSec as Number;
    var settings as Settings;
    var weather as WeatherSnapshot? = null;
    var secondsFrozen as Boolean = false;
    private var _weatherLoaded as Boolean = false;
    private var _info as Gregorian.Info? = null;
    private var _activity as ActivityMonitor.Info? = null;
    private var _stats as System.Stats? = null;
    private var _device as System.DeviceSettings? = null;

    function initialize(now as Time.Moment, settings as Settings) {
        self.now = now;
        self.nowSec = now.value();
        self.settings = settings;
    }

    function info() as Gregorian.Info {
        if (_info == null) {
            _info = Gregorian.info(now, Time.FORMAT_MEDIUM);
        }
        return _info as Gregorian.Info;
    }

    function activity() as ActivityMonitor.Info {
        if (_activity == null) {
            _activity = ActivityMonitor.getInfo();
        }
        return _activity as ActivityMonitor.Info;
    }

    function stats() as System.Stats {
        if (_stats == null) {
            _stats = System.getSystemStats();
        }
        return _stats as System.Stats;
    }

    function device() as System.DeviceSettings {
        if (_device == null) {
            _device = System.getDeviceSettings();
        }
        return _device as System.DeviceSettings;
    }

    function statute() as Boolean {
        return device().distanceUnits == System.UNIT_STATUTE;
    }

    function tempStatute() as Boolean {
        return device().temperatureUnits == System.UNIT_STATUTE;
    }

    function elevationStatute() as Boolean {
        return device().elevationUnits == System.UNIT_STATUTE;
    }

    function wx() as WeatherSnapshot? {
        if (!_weatherLoaded) {
            _weatherLoaded = true;
            var sun = Health.nextSunEvent(now);
            var isDay = sun == null ? null : !(sun[0] as Boolean);
            weather = WeatherRepo.current(nowSec, settings.wxAuto, isDay);
        }
        return weather;
    }
}

//! A rendered field: icon glyph, text, colour override and optional badge.
class FieldValue {
    var icon as String?;
    var text as String;
    var color as Number?;
    var badge as String?;

    function initialize(icon as String?, text as String, color as Number?, badge as String?) {
        self.icon = icon;
        self.text = text;
        self.color = color;
        self.badge = badge;
    }
}

module Fields {
    function value(id as Number, c as FieldCtx) as FieldValue? {
        switch (id) {
            case Fid.DATE:
                var date = c.info();
                return new FieldValue(null, (date.month as String).toUpper() + " " + date.day, null, null);
            case Fid.WEEKDAY:
                return new FieldValue(null, (c.info().day_of_week as String).toUpper(), null, null);
            case Fid.STEPS:
                return new FieldValue(Icons.STEPS, Fmt.number(c.activity().steps), null, null);
            case Fid.DISTANCE:
                var cm = c.activity().distance;
                return new FieldValue(Icons.DISTANCE, cm != null ? Fmt.distance(cm, c.statute()) : Fmt.NONE, null, null);
            case Fid.CALORIES:
                return new FieldValue(Icons.CALORIES, Fmt.number(c.activity().calories), null, null);
            case Fid.FLOORS:
                var floors = (ActivityMonitor.Info has :floorsClimbed) ? c.activity().floorsClimbed : null;
                return new FieldValue(Icons.FLOORS, Fmt.number(floors), null, null);
            case Fid.ACTIVE:
                var week = (ActivityMonitor.Info has :activeMinutesWeek) ? c.activity().activeMinutesWeek : null;
                return new FieldValue(Icons.ACTIVE, Fmt.number(week != null ? week.total : null), null, null);
            case Fid.HEART:
                return new FieldValue(Icons.HEART, liveText(id) as String, null, null);
            case Fid.BODY_BATTERY:
                return new FieldValue(Icons.BODY_BATTERY, Fmt.number(Health.bodyBattery(c.nowSec)), null, null);
            case Fid.STRESS:
                return new FieldValue(Icons.STRESS, Fmt.number(Health.stress(c.nowSec)), null, null);
            case Fid.BATTERY:
                return new FieldValue(Icons.BATTERY, Fmt.percent(Math.round(c.stats().battery).toNumber()), null, null);
            case Fid.BATTERY_DAYS:
                var days = (System.Stats has :batteryInDays) ? c.stats().batteryInDays : null;
                return new FieldValue(Icons.BATTERY, days != null ? days.toNumber() + "d" : Fmt.NONE, null, null);
            case Fid.NOTIFICATIONS:
                return new FieldValue(Icons.NOTIFICATIONS, Fmt.number(c.device().notificationCount), null, null);
            case Fid.BLUETOOTH:
                var on = c.device().phoneConnected;
                return new FieldValue(on ? Icons.BLUETOOTH : Icons.BLUETOOTH_OFF, "", on ? null : c.settings.colors[Settings.DIM], null);
            case Fid.ALARMS:
                return new FieldValue(Icons.ALARM, Fmt.number(c.device().alarmCount), null, null);
            case Fid.WEATHER:
                return weather(c);
            case Fid.TEMP_RANGE:
                var wx = c.wx();
                var low = wx != null ? wx.low : null;
                var high = wx != null ? wx.high : null;
                var range = low != null && high != null
                    ? Fmt.tempValue(low, c.tempStatute()) + "/" + Fmt.tempValue(high, c.tempStatute())
                    : Fmt.NONE;
                return new FieldValue(Icons.THERMOMETER, range, null, null);
            case Fid.RAIN:
                var w = c.wx();
                return new FieldValue(Icons.RAIN, Fmt.percent(w != null ? w.rainChance : null), null, null);
            case Fid.SUN:
                return sun(c);
            case Fid.ALTITUDE:
                return new FieldValue(Icons.ALTITUDE, Fmt.altitude(Health.altitude(c.nowSec), c.elevationStatute()), null, null);
            case Fid.PRESSURE:
                var p = Health.pressure(c.nowSec);
                return new FieldValue(Icons.PRESSURE, p != null ? Math.round(p).toNumber().toString() : Fmt.NONE, null, null);
            case Fid.SECONDS:
                return new FieldValue(Icons.TIMER, c.secondsFrozen ? Fmt.NONE : liveText(id) as String, null, null);
        }
        return null;
    }

    //! Cheap text of the per-second fields, or null for other fields.
    function liveText(id as Number) as String? {
        if (id == Fid.SECONDS) {
            return System.getClockTime().sec.format("%02d");
        }
        return id == Fid.HEART ? Fmt.number(Health.heartRate()) : null;
    }

    function weather(c as FieldCtx) as FieldValue {
        var wx = c.wx();
        if (wx == null) {
            return new FieldValue(Icons.THERMOMETER, Fmt.NONE, c.settings.colors[Settings.DIM], null);
        }
        var badge = wx.swiss && c.settings.chMark ? "CH" : null;
        return new FieldValue(wx.glyph, Fmt.temp(wx.temp, c.tempStatute()), wx.stale ? c.settings.colors[Settings.DIM] : null, badge);
    }

    function sun(c as FieldCtx) as FieldValue {
        var ev = Health.nextSunEvent(c.now);
        if (ev == null) {
            return new FieldValue(Icons.SUNRISE, Fmt.NONE, null, null);
        }
        var t = Gregorian.info(new Time.Moment(ev[1] as Number), Time.FORMAT_SHORT);
        var icon = (ev[0] as Boolean) ? Icons.SUNRISE : Icons.SUNSET;
        return new FieldValue(icon, Fmt.hm(t.hour, t.min, c.device().is24Hour), null, null);
    }

    //! Gauge fill in 0..1 and whether high values are bad, or null when off/unknown.
    function gauge(id as Number, c as FieldCtx) as Array? {
        var f = null;
        var inverted = false;
        switch (id) {
            case Gid.BATTERY:
                f = c.stats().battery / 100.0;
                break;
            case Gid.BODY_BATTERY:
                var bb = Health.bodyBattery(c.nowSec);
                f = bb != null ? bb / 100.0 : null;
                break;
            case Gid.STRESS:
                var st = Health.stress(c.nowSec);
                f = st != null ? st / 100.0 : null;
                inverted = true;
                break;
            case Gid.STEPS:
                f = ratio(c.activity().steps, c.activity().stepGoal);
                break;
            case Gid.FLOORS:
                if (ActivityMonitor.Info has :floorsClimbed) {
                    f = ratio(c.activity().floorsClimbed, c.activity().floorsClimbedGoal);
                }
                break;
            case Gid.ACTIVE:
                if (ActivityMonitor.Info has :activeMinutesWeek) {
                    var week = c.activity().activeMinutesWeek;
                    f = ratio(week != null ? week.total : null, c.activity().activeMinutesWeekGoal);
                }
                break;
        }
        return f == null ? null : [f, inverted];
    }

    function ratio(v as Number?, goal as Number?) as Float? {
        if (v == null || goal == null || goal <= 0) {
            return null;
        }
        return v.toFloat() / goal;
    }
}
