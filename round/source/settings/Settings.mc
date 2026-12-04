import Toybox.Application;
import Toybox.Lang;

//! Immutable snapshot of the user settings, rebuilt only when they change.
class Settings {
    enum ColorRole { BG, HOUR, MIN, VALUE, ICON, LINE, GAUGE, DIM }

    var slots as Array<Number>;
    var gaugeLeft as Number;
    var gaugeRight as Number;
    var colors as Array<Number>;
    var hourOutline as Boolean;
    var minOutline as Boolean;
    var dividers as Boolean;
    var ticks as Boolean;
    var gaugeLevel as Boolean;
    var chMark as Boolean;
    var live as Boolean;
    var wxAuto as Boolean;
    var wxInterval as Number;
    //! Slot indices redrawn every second in low power mode.
    var liveSlots as Array<Number>;

    function initialize() {
        var n = Catalog.SLOT_KEYS.size();
        slots = new Array<Number>[n];
        liveSlots = [] as Array<Number>;
        live = bool("live", false);
        for (var i = 0; i < n; i++) {
            slots[i] = num(Catalog.SLOT_KEYS[i], Fid.EMPTY);
            if (live && (slots[i] == Fid.SECONDS || slots[i] == Fid.HEART)) {
                liveSlots.add(i);
            }
        }
        gaugeLeft = num("gaugeL", Gid.OFF);
        gaugeRight = num("gaugeR", Gid.OFF);
        colors = Settings.palette();
        hourOutline = num("hourStyle", 0) == 0;
        minOutline = num("minStyle", 1) == 0;
        dividers = bool("dividers", true);
        ticks = bool("ticks", false);
        gaugeLevel = bool("gaugeLevel", false);
        chMark = bool("chMark", true);
        wxAuto = num("wxSource", 0) == 0;
        wxInterval = num("wxInterval", 1);
    }

    static function num(key as String, fallback as Number) as Number {
        var v = Application.Properties.getValue(key);
        return v instanceof Number ? v : fallback;
    }

    static function bool(key as String, fallback as Boolean) as Boolean {
        var v = Application.Properties.getValue(key);
        return v instanceof Boolean ? v : fallback;
    }

    //! Colours of the selected theme, or the custom colours for theme 0.
    static function palette() as Array<Number> {
        var theme = num("theme", 1);
        if (theme > 0 && theme < Catalog.THEMES.size()) {
            return Catalog.THEMES[theme] as Array<Number>;
        }
        var keys = Catalog.COLOR_KEYS;
        var out = new Array<Number>[keys.size()];
        var fallback = Catalog.THEMES[1] as Array<Number>;
        for (var i = 0; i < keys.size(); i++) {
            out[i] = num(keys[i], fallback[i]);
        }
        return out;
    }

    //! Switches to the custom theme, keeping the current colours, then changes one.
    static function setColor(role as Number, color as Number) as Void {
        var current = palette();
        var keys = Catalog.COLOR_KEYS;
        for (var i = 0; i < keys.size(); i++) {
            Application.Properties.setValue(keys[i], i == role ? color : current[i]);
        }
        Application.Properties.setValue("theme", 0);
    }
}
