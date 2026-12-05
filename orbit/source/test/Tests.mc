import Toybox.Lang;
import Toybox.Test;

(:test)
function geoDetectsSwissCities(logger as Logger) as Boolean {
    Test.assert(Geo.inSwitzerland(47.37, 8.54));
    Test.assert(Geo.inSwitzerland(46.20, 6.14));
    Test.assert(Geo.inSwitzerland(46.00, 8.95));
    Test.assert(!Geo.inSwitzerland(48.85, 2.35));
    Test.assert(!Geo.inSwitzerland(45.46, 9.19));
    Test.assert(!Geo.inSwitzerland(52.52, 13.40));
    return true;
}

(:test)
function openMeteoReduceKeepsShownValues(logger as Logger) as Boolean {
    var data = {
        "current" => {
            "temperature_2m" => 12.6, "weather_code" => 3, "is_day" => 1,
            "wind_speed_10m" => 17.6, "wind_direction_10m" => 225
        },
        "daily" => {
            "temperature_2m_min" => [4.2],
            "temperature_2m_max" => [14.5],
            "precipitation_probability_max" => [40]
        }
    };
    var out = OpenMeteo.reduce(data, 1000) as Dictionary;
    Test.assertEqual(out["t"], 13);
    Test.assertEqual(out["c"], 3);
    Test.assertEqual(out["d"], 1);
    Test.assertEqual(out["lo"], 4);
    Test.assertEqual(out["hi"], 15);
    Test.assertEqual(out["p"], 40);
    Test.assertEqual(out["ts"], 1000);
    Test.assertEqual(out["ws"], 18);
    Test.assertEqual(out["wd"], 225);
    return true;
}

(:test)
function openMeteoReduceRejectsErrors(logger as Logger) as Boolean {
    Test.assert(OpenMeteo.reduce({ "error" => true, "reason" => "No data" }, 1) == null);
    Test.assert(OpenMeteo.reduce({ "current" => { "temperature_2m" => null, "weather_code" => 1 } }, 1) == null);
    var partial = OpenMeteo.reduce({ "current" => { "temperature_2m" => -2.4, "weather_code" => 71, "is_day" => 0 } }, 5) as Dictionary;
    Test.assertEqual(partial["t"], -2);
    Test.assertEqual(partial["d"], 0);
    Test.assert(partial["lo"] == null);
    Test.assert(partial["ws"] == null);
    return true;
}

(:test)
function weatherPolicyPrefersFreshSwissData(logger as Logger) as Boolean {
    var now = 100000;
    Test.assertEqual(WeatherPolicy.choose(null, now, true, true), WeatherPolicy.GARMIN);
    Test.assertEqual(WeatherPolicy.choose(now - 60, now, true, true), WeatherPolicy.SWISS);
    Test.assertEqual(WeatherPolicy.choose(now - 3 * 3600, now, true, true), WeatherPolicy.SWISS_STALE);
    Test.assertEqual(WeatherPolicy.choose(now - 7 * 3600, now, true, true), WeatherPolicy.GARMIN);
    Test.assertEqual(WeatherPolicy.choose(now - 60, now, false, true), WeatherPolicy.GARMIN);
    Test.assertEqual(WeatherPolicy.choose(now - 60, now, true, false), WeatherPolicy.GARMIN);
    return true;
}

(:test)
function wmoCodesMapToIcons(logger as Logger) as Boolean {
    Test.assertEqual(WeatherIcons.forWmo(0, true), "a");
    Test.assertEqual(WeatherIcons.forWmo(0, false), "b");
    Test.assertEqual(WeatherIcons.forWmo(2, false), "d");
    Test.assertEqual(WeatherIcons.forWmo(3, true), "e");
    Test.assertEqual(WeatherIcons.forWmo(45, true), "f");
    Test.assertEqual(WeatherIcons.forWmo(61, true), "g");
    Test.assertEqual(WeatherIcons.forWmo(65, true), "h");
    Test.assertEqual(WeatherIcons.forWmo(75, true), "i");
    Test.assertEqual(WeatherIcons.forWmo(66, true), "j");
    Test.assertEqual(WeatherIcons.forWmo(95, true), "l");
    Test.assertEqual(WeatherIcons.forWmo(500, true), "e");
    return true;
}

(:test)
function garminConditionsMapToIcons(logger as Logger) as Boolean {
    Test.assertEqual(WeatherIcons.GARMIN_GLYPHS.length(), 54);
    Test.assertEqual(WeatherIcons.forGarmin(0, true), "a");
    Test.assertEqual(WeatherIcons.forGarmin(0, false), "b");
    Test.assertEqual(WeatherIcons.forGarmin(15, true), "h");
    Test.assertEqual(WeatherIcons.forGarmin(20, true), "e");
    Test.assertEqual(WeatherIcons.forGarmin(53, true), "e");
    Test.assertEqual(WeatherIcons.forGarmin(99, true), "e");
    return true;
}

(:test)
function formattingHelpers(logger as Logger) as Boolean {
    Test.assertEqual(Fmt.hm(18, 5, true), "18:05");
    Test.assertEqual(Fmt.hm(18, 5, false), "6:05");
    Test.assertEqual(Fmt.hm(0, 30, false), "12:30");
    Test.assertEqual(Fmt.temp(20, false), "20°");
    Test.assertEqual(Fmt.temp(20, true), "68°");
    Test.assertEqual(Fmt.temp(-3, false), "-3°");
    Test.assertEqual(Fmt.temp(null, false), "--");
    Test.assertEqual(Fmt.distance(523000, false), "5.2km");
    Test.assertEqual(Fmt.tempValue(20, true), 68);
    Test.assertEqual(FaceView.displayHour(0, false), 12);
    Test.assertEqual(FaceView.displayHour(13, false), 1);
    Test.assertEqual(FaceView.displayHour(13, true), 13);
    return true;
}

(:test)
function sunPicksNextEvent(logger as Logger) as Boolean {
    var before = Sun.pick(100, 200, 300, 1000) as Array;
    Test.assertEqual(before[0], true);
    Test.assertEqual(before[1], 200);
    var day = Sun.pick(250, 200, 300, 1000) as Array;
    Test.assertEqual(day[0], false);
    var night = Sun.pick(400, 200, 300, 1000) as Array;
    Test.assertEqual(night[1], 1000);
    Test.assert(Sun.pick(400, null, null, null) == null);
    return true;
}

(:test)
function geometryIsSymmetric(logger as Logger) as Boolean {
    var g = new Geometry(280, 280);
    for (var i = 2; i <= 4; i++) {
        Test.assertEqual(g.slotX[i] - g.cx, g.cx - g.slotX[i + 3]);
        Test.assertEqual(g.iconY[i], g.iconY[i + 3]);
    }
    Test.assert(g.isInline(0));
    Test.assert(!g.isInline(8));
    Test.assertEqual(g.dividers().size(), 8);
    var small = new Geometry(260, 260);
    Test.assert(small.gaugeRadius < g.gaugeRadius);
    return true;
}

(:test)
function gaugeSegmentsAndLevels(logger as Logger) as Boolean {
    Test.assertEqual(Renderer.litSegments(0.0, 6), 0);
    Test.assertEqual(Renderer.litSegments(0.01, 6), 1);
    Test.assertEqual(Renderer.litSegments(0.5, 6), 3);
    Test.assertEqual(Renderer.litSegments(1.7, 6), 6);
    Test.assertEqual(Renderer.levelColor(0.1, false), Renderer.LEVEL_LOW);
    Test.assertEqual(Renderer.levelColor(0.9, false), Renderer.LEVEL_HIGH);
    Test.assertEqual(Renderer.levelColor(0.9, true), Renderer.LEVEL_LOW);
    return true;
}

(:test)
function windArrowPointsDownwind(logger as Logger) as Boolean {
    Test.assertEqual(Icons.windArrow(0), "4");
    Test.assertEqual(Icons.windArrow(90), "6");
    Test.assertEqual(Icons.windArrow(180), "0");
    Test.assertEqual(Icons.windArrow(225), "1");
    Test.assertEqual(Icons.windArrow(359), "4");
    Test.assertEqual(Icons.windArrow(337), "3");
    Test.assertEqual(Icons.windArrow(338), "4");
    Test.assertEqual(Fmt.compass(0), "N");
    Test.assertEqual(Fmt.compass(22), "N");
    Test.assertEqual(Fmt.compass(23), "NE");
    Test.assertEqual(Fmt.compass(270), "W");
    Test.assertEqual(Fmt.compass(337), "NW");
    Test.assertEqual(Fmt.compass(338), "N");
    Test.assertEqual(Fmt.compass(360), "N");
    Test.assertEqual(Fmt.wind(18, false), "18");
    Test.assertEqual(Fmt.wind(18, true), "11");
    Test.assertEqual(WeatherRepo.msToKmh(5.0), 18);
    Test.assert(WeatherRepo.msToKmh(null) == null);
    return true;
}

(:test)
function batteryIconFillsInTenPercentSteps(logger as Logger) as Boolean {
    Test.assertEqual(Icons.battery(0), "o");
    Test.assertEqual(Icons.battery(4), "o");
    Test.assertEqual(Icons.battery(5), "p");
    Test.assertEqual(Icons.battery(50), "t");
    Test.assertEqual(Icons.battery(94), "x");
    Test.assertEqual(Icons.battery(100), "y");
    Test.assertEqual(Icons.battery(130), "y");
    return true;
}

(:test)
class FakeSample {
    var data;

    function initialize(d) {
        data = d;
    }
}

(:test)
class FakeHistory {
    var _samples as Array;
    var _i as Number = 0;

    function initialize(samples as Array) {
        _samples = samples;
    }

    function next() {
        if (_i >= _samples.size()) {
            return null;
        }
        _i++;
        return _samples[_i - 1];
    }
}

(:test)
function historySkipsSamplesWithoutData(logger as Logger) as Boolean {
    var gaps = new FakeHistory([new FakeSample(null), new FakeSample(null), new FakeSample(57), new FakeSample(60)]);
    Test.assertEqual(Health.newest(gaps), 57);
    Test.assertEqual(Health.newest(new FakeHistory([new FakeSample(42)])), 42);
    Test.assert(Health.newest(new FakeHistory([new FakeSample(null)])) == null);
    Test.assert(Health.newest(new FakeHistory([])) == null);
    Test.assert(Health.newest(null) == null);
    return true;
}

(:test)
function unknownGaugeValueShowsEmptyTrack(logger as Logger) as Boolean {
    Test.assertEqual(Fields.percent(null), 0.0);
    Test.assertEqual(Fields.percent(0), 0.0);
    Test.assertEqual(Fields.percent(42), 0.42);
    return true;
}
