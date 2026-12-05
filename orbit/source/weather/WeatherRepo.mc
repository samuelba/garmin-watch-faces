import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.Time;
import Toybox.Weather;

class WeatherSnapshot {
    var glyph as String;
    var temp as Number?;
    var low as Number?;
    var high as Number?;
    var rainChance as Number?;
    var windKmh as Number?;
    var windBearing as Number?;
    var swiss as Boolean;
    var stale as Boolean;

    function initialize(
        glyph as String, temp as Number?, low as Number?, high as Number?, rainChance as Number?,
        windKmh as Number?, windBearing as Number?, swiss as Boolean, stale as Boolean
    ) {
        self.glyph = glyph;
        self.temp = temp;
        self.low = low;
        self.high = high;
        self.rainChance = rainChance;
        self.windKmh = windKmh;
        self.windBearing = windBearing;
        self.swiss = swiss;
        self.stale = stale;
    }
}

module WeatherPolicy {
    enum Source { GARMIN, SWISS, SWISS_STALE }

    const FRESH_SECONDS = 2 * 3600;
    const MAX_SECONDS = 6 * 3600;

    function choose(swissTs as Number?, now as Number, inSwitzerland as Boolean, auto as Boolean) as Source {
        if (!auto || !inSwitzerland || swissTs == null) {
            return GARMIN;
        }
        var age = now - swissTs;
        if (age <= FRESH_SECONDS) {
            return SWISS;
        }
        return age <= MAX_SECONDS ? SWISS_STALE : GARMIN;
    }
}

module WeatherIcons {
    const UNKNOWN = "e";
    // Index = Weather.CONDITION_* value (0..53).
    const GARMIN_GLYPHS = "aceginljffmgkgghiijjejcagghgkffgnfjfnnffanlijgijijjjce";

    function forWmo(code as Number, isDay as Boolean) as String {
        var g = UNKNOWN;
        if (code <= 1) {
            g = "a";
        } else if (code == 2) {
            g = "c";
        } else if (code == 3) {
            g = "e";
        } else if (code == 45 || code == 48) {
            g = "f";
        } else if (code == 56 || code == 57 || code == 66 || code == 67) {
            g = "j";
        } else if (code == 65 || code == 82) {
            g = "h";
        } else if ((code >= 51 && code <= 63) || code == 80 || code == 81) {
            g = "g";
        } else if ((code >= 71 && code <= 77) || code == 85 || code == 86) {
            g = "i";
        } else if (code >= 95 && code <= 99) {
            g = "l";
        }
        return isDay ? g : night(g);
    }

    function forGarmin(condition as Number, isDay as Boolean) as String {
        if (condition < 0 || condition >= GARMIN_GLYPHS.length()) {
            return UNKNOWN;
        }
        var g = GARMIN_GLYPHS.substring(condition, condition + 1) as String;
        return isDay ? g : night(g);
    }

    function night(g as String) as String {
        if (g.equals("a")) {
            return "b";
        }
        return g.equals("c") ? "d" : g;
    }
}

module WeatherRepo {
    const POSITION_EPSILON = 0.02;
    const INTERVALS = [15, 30, 60];

    var _swiss as Dictionary? = null;
    var _inSwitzerland as Boolean = false;

    function load() as Void {
        var wx = Application.Storage.getValue("wx");
        _swiss = wx instanceof Dictionary ? wx : null;
        _inSwitzerland = Geo.storedInSwitzerland();
    }

    function storeSwiss(data) as Void {
        if (data instanceof Dictionary) {
            Application.Storage.setValue("wx", data);
            _swiss = data;
        }
    }

    //! isDay is null when sunrise/sunset is unknown.
    function current(now as Number, auto as Boolean, isDay as Boolean?) as WeatherSnapshot? {
        var swissTs = _swiss != null ? _swiss["ts"] as Number? : null;
        var source = WeatherPolicy.choose(swissTs, now, _inSwitzerland, auto);
        if (source != WeatherPolicy.GARMIN) {
            var wx = _swiss as Dictionary;
            var day = isDay != null ? isDay : wx["d"] != 0;
            var wind = wx["ws"] != null ? [wx["ws"], wx["wd"]] : garminWind();
            return new WeatherSnapshot(
                WeatherIcons.forWmo(wx["c"] as Number, day),
                wx["t"] as Number?, wx["lo"] as Number?, wx["hi"] as Number?, wx["p"] as Number?,
                wind[0] as Number?, wind[1] as Number?,
                true, source == WeatherPolicy.SWISS_STALE
            );
        }
        return garmin(isDay != null ? isDay : true);
    }

    function garmin(isDay as Boolean) as WeatherSnapshot? {
        var cc = Weather.getCurrentConditions();
        if (cc == null) {
            return null;
        }
        var condition = cc.condition;
        return new WeatherSnapshot(
            condition != null ? WeatherIcons.forGarmin(condition, isDay) : WeatherIcons.UNKNOWN,
            toNumber(cc.temperature), toNumber(cc.lowTemperature), toNumber(cc.highTemperature),
            toNumber(cc.precipitationChance), msToKmh(cc.windSpeed), toNumber(cc.windBearing), false, false
        );
    }

    //! [km/h, bearing] from Garmin weather, for MeteoSwiss data stored before wind was fetched.
    function garminWind() as Array {
        var cc = Weather.getCurrentConditions();
        return cc != null ? [msToKmh(cc.windSpeed), toNumber(cc.windBearing)] : [null, null];
    }

    function toNumber(v) as Number? {
        return (v instanceof Number || v instanceof Float) ? v.toNumber() : null;
    }

    function msToKmh(v) as Number? {
        return (v instanceof Number || v instanceof Float) ? Math.round(v * 3.6).toNumber() : null;
    }

    //! Remembers the last known position for MeteoSwiss lookups and sunrise/sunset.
    function refreshPosition() as Void {
        var loc = null;
        var fix = Position.getInfo();
        if (fix != null && fix.accuracy != null && fix.accuracy >= Position.QUALITY_LAST_KNOWN) {
            loc = fix.position;
        }
        if (loc == null) {
            var cc = Weather.getCurrentConditions();
            loc = cc != null ? cc.observationLocationPosition : null;
        }
        if (loc == null) {
            return;
        }
        var deg = loc.toDegrees();
        var old = Geo.storedPosition();
        if (old == null || (old[0] - deg[0]).abs() > POSITION_EPSILON || (old[1] - deg[1]).abs() > POSITION_EPSILON) {
            Application.Storage.setValue("pos", [deg[0].toFloat(), deg[1].toFloat()]);
            _inSwitzerland = Geo.inSwitzerland(deg[0], deg[1]);
        }
    }

    function syncSchedule(auto as Boolean, intervalIndex as Number) as Void {
        if (!(Toybox has :Background)) {
            return;
        }
        var registered = Background.getTemporalEventRegisteredTime();
        if (auto && _inSwitzerland) {
            var idx = intervalIndex >= 0 && intervalIndex < INTERVALS.size() ? intervalIndex : 1;
            var seconds = (INTERVALS[idx] as Number) * 60;
            if (!(registered instanceof Time.Duration) || registered.value() != seconds) {
                Background.registerForTemporalEvent(new Time.Duration(seconds));
            }
        } else if (registered != null) {
            Background.deleteTemporalEvent();
        }
    }
}
