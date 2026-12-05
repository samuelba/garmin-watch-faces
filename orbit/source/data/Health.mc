import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Lang;
import Toybox.Position;
import Toybox.SensorHistory;
import Toybox.Time;
import Toybox.Weather;

//! Sensor readings that are expensive to query, cached for a few minutes.
module Health {
    const TTL = 300;
    const LOOKBACK = 3600;

    var _bodyBattery as Number? = null;
    var _bodyBatteryTs as Number = 0;
    var _stress as Number? = null;
    var _stressTs as Number = 0;
    var _altitude as Float? = null;
    var _altitudeTs as Number = 0;
    var _pressure as Float? = null;
    var _pressureTs as Number = 0;
    var _sun as Array? = null;
    var _sunTs as Number = 0;

    function heartRate() as Number? {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        if (ActivityMonitor has :getHeartRateHistory) {
            var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
            if (sample != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                return sample.heartRate;
            }
        }
        return null;
    }

    function bodyBattery(now as Number) as Number? {
        if (now - _bodyBatteryTs >= TTL) {
            _bodyBatteryTs = now;
            _bodyBattery = (SensorHistory has :getBodyBatteryHistory)
                ? toNumber(newest(SensorHistory.getBodyBatteryHistory(recent())))
                : null;
        }
        return _bodyBattery;
    }

    function stress(now as Number) as Number? {
        if (now - _stressTs >= TTL) {
            _stressTs = now;
            _stress = (SensorHistory has :getStressHistory)
                ? toNumber(newest(SensorHistory.getStressHistory(recent())))
                : null;
        }
        return _stress;
    }

    function altitude(now as Number) as Float? {
        if (now - _altitudeTs >= TTL) {
            _altitudeTs = now;
            _altitude = (SensorHistory has :getElevationHistory)
                ? toFloat(newest(SensorHistory.getElevationHistory(recent())))
                : null;
        }
        return _altitude;
    }

    //! Pressure in hPa.
    function pressure(now as Number) as Float? {
        if (now - _pressureTs >= TTL) {
            _pressureTs = now;
            var pa = (SensorHistory has :getPressureHistory)
                ? toFloat(newest(SensorHistory.getPressureHistory(recent())))
                : null;
            _pressure = pa != null ? pa / 100.0 : null;
        }
        return _pressure;
    }

    //! Next sunrise or sunset as [isSunrise, epochSeconds], or null without a known position.
    function nextSunEvent(now as Time.Moment) as Array? {
        var nowSec = now.value();
        var cached = _sun;
        if (cached != null && nowSec - _sunTs < 600 && nowSec < (cached[1] as Number)) {
            return cached;
        }
        _sunTs = nowSec;
        _sun = null;
        var pos = Geo.storedPosition();
        if (pos == null || !(Weather has :getSunrise)) {
            return null;
        }
        var loc = new Position.Location({ :latitude => pos[0], :longitude => pos[1], :format => :degrees });
        var rise = Weather.getSunrise(loc, now);
        var set = Weather.getSunset(loc, now);
        var nextRise = Weather.getSunrise(loc, now.add(new Time.Duration(86400)));
        _sun = Sun.pick(nowSec, seconds(rise), seconds(set), seconds(nextRise));
        return _sun;
    }

    function seconds(m as Time.Moment?) as Number? {
        return m != null ? m.value() : null;
    }

    function recent() {
        return { :period => new Time.Duration(LOOKBACK) };
    }

    //! Data of the newest sample that has any: the newest one is often empty
    //! (off wrist, during an activity, not yet computed).
    function newest(iter) {
        if (iter == null) {
            return null;
        }
        for (var sample = iter.next(); sample != null; sample = iter.next()) {
            if (sample.data != null) {
                return sample.data;
            }
        }
        return null;
    }

    function toNumber(v) as Number? {
        return (v instanceof Number || v instanceof Float) ? v.toNumber() : null;
    }

    function toFloat(v) as Float? {
        return (v instanceof Number || v instanceof Float) ? v.toFloat() : null;
    }
}

module Sun {
    function pick(now as Number, rise as Number?, set as Number?, nextRise as Number?) as Array? {
        if (rise != null && now < rise) {
            return [true, rise];
        }
        if (set != null && now < set) {
            return [false, set];
        }
        return nextRise != null ? [true, nextRise] : null;
    }
}
