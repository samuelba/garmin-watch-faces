import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;

(:background)
module Geo {
    const CH_LAT_MIN = 45.80;
    const CH_LAT_MAX = 47.81;
    const CH_LON_MIN = 5.95;
    const CH_LON_MAX = 10.50;

    function inSwitzerland(lat as Numeric, lon as Numeric) as Boolean {
        return lat >= CH_LAT_MIN && lat <= CH_LAT_MAX && lon >= CH_LON_MIN && lon <= CH_LON_MAX;
    }

    function storedPosition() as Array<Float>? {
        var pos = Application.Storage.getValue("pos");
        if (pos instanceof Array && pos.size() == 2) {
            return pos as Array<Float>;
        }
        return null;
    }

    function storedInSwitzerland() as Boolean {
        var pos = storedPosition();
        return pos != null && inSwitzerland(pos[0], pos[1]);
    }
}

(:background)
module OpenMeteo {
    const URL = "https://api.open-meteo.com/v1/forecast";

    function params(lat as Numeric, lon as Numeric) as Dictionary {
        return {
            "latitude" => lat.format("%.3f"),
            "longitude" => lon.format("%.3f"),
            "models" => "meteoswiss_icon_seamless",
            "current" => "temperature_2m,weather_code,is_day,wind_speed_10m,wind_direction_10m",
            "daily" => "temperature_2m_max,temperature_2m_min,precipitation_probability_max",
            "forecast_days" => 1,
            "timezone" => "auto"
        };
    }

    //! Shrinks an Open-Meteo forecast response to the few values the face shows.
    function reduce(data as Dictionary, now as Number) as Dictionary<String, Number>? {
        var current = data["current"];
        if (!(current instanceof Dictionary)) {
            return null;
        }
        var temp = current["temperature_2m"];
        var code = current["weather_code"];
        if (!(temp instanceof Number || temp instanceof Float) || !(code instanceof Number || code instanceof Float)) {
            return null;
        }
        var out = {
            "t" => roundToNumber(temp),
            "c" => code.toNumber(),
            "d" => current["is_day"] == 0 ? 0 : 1,
            "ts" => now
        } as Dictionary<String, Number>;
        putNumber(out, "ws", current["wind_speed_10m"]);
        putNumber(out, "wd", current["wind_direction_10m"]);
        var daily = data["daily"];
        if (daily instanceof Dictionary) {
            putFirst(out, "lo", daily["temperature_2m_min"]);
            putFirst(out, "hi", daily["temperature_2m_max"]);
            putFirst(out, "p", daily["precipitation_probability_max"]);
        }
        return out;
    }

    function putFirst(out as Dictionary<String, Number>, key as String, series) as Void {
        if (series instanceof Array && series.size() > 0) {
            putNumber(out, key, series[0]);
        }
    }

    function putNumber(out as Dictionary<String, Number>, key as String, v) as Void {
        if (v instanceof Number || v instanceof Float) {
            out[key] = roundToNumber(v);
        }
    }

    function roundToNumber(v as Numeric) as Number {
        return Math.round(v.toFloat()).toNumber();
    }
}

(:background)
class WeatherService extends System.ServiceDelegate {

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        var pos = Geo.storedPosition();
        if (pos == null || !Geo.inSwitzerland(pos[0], pos[1]) || !System.getDeviceSettings().phoneConnected) {
            Background.exit(null);
            return;
        }
        Communications.makeWebRequest(
            OpenMeteo.URL,
            OpenMeteo.params(pos[0], pos[1]),
            {
                :method => Communications.HTTP_REQUEST_METHOD_GET,
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            },
            method(:onResponse)
        );
    }

    function onResponse(code as Number, data as Dictionary or String or Null) as Void {
        var out = null;
        if (code == 200 && data instanceof Dictionary) {
            out = OpenMeteo.reduce(data, Time.now().value());
        }
        Background.exit(out);
    }
}
