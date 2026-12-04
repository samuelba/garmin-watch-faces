import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! On-watch settings: long-press the face, Watch Face, Customize.
module SettingsMenu {
    const TOGGLE_DISPLAY = ["dividers", "ticks", "gaugeLevel", "live"];
    const TOGGLE_DISPLAY_NAMES = [Rez.Strings.dividers, Rez.Strings.ticks, Rez.Strings.gaugeLevel, Rez.Strings.live];
    const TOGGLE_WEATHER = ["chMark"];
    const TOGGLE_WEATHER_NAMES = [Rez.Strings.chMark];

    function root() as [WatchUi.Views, WatchUi.InputDelegates] {
        var menu = new WatchUi.Menu2({ :title => Rez.Strings.Customize });
        menu.addItem(choiceItem("theme", Rez.Strings.theme));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.Slots, null, :slots, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.Gauges, null, :gauges, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.Colors, null, :colors, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.Display, null, :display, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.Weather, null, :weather, null));
        return [menu, new PropertyMenuDelegate()];
    }

    function submenu(id as Symbol) as WatchUi.Menu2 {
        var menu;
        if (id == :slots) {
            menu = new WatchUi.Menu2({ :title => Rez.Strings.Slots });
            addChoices(menu, Catalog.SLOT_KEYS, Catalog.SLOT_NAMES);
        } else if (id == :gauges) {
            menu = new WatchUi.Menu2({ :title => Rez.Strings.Gauges });
            addChoices(menu, Catalog.GAUGE_KEYS, Catalog.GAUGE_SLOT_NAMES);
        } else if (id == :colors) {
            menu = new WatchUi.Menu2({ :title => Rez.Strings.Colors });
            addChoices(menu, Catalog.COLOR_KEYS, Catalog.COLOR_ROLE_NAMES);
        } else if (id == :display) {
            menu = new WatchUi.Menu2({ :title => Rez.Strings.Display });
            addChoices(menu, ["hourStyle", "minStyle"], [Rez.Strings.hourStyle, Rez.Strings.minStyle]);
            addToggles(menu, TOGGLE_DISPLAY, TOGGLE_DISPLAY_NAMES);
        } else {
            menu = new WatchUi.Menu2({ :title => Rez.Strings.Weather });
            addChoices(menu, ["wxSource", "wxInterval"], [Rez.Strings.wxSource, Rez.Strings.wxInterval]);
            addToggles(menu, TOGGLE_WEATHER, TOGGLE_WEATHER_NAMES);
        }
        return menu;
    }

    function addChoices(menu as WatchUi.Menu2, keys as Array<String>, titles as Array) as Void {
        for (var i = 0; i < keys.size(); i++) {
            menu.addItem(choiceItem(keys[i], titles[i]));
        }
    }

    function addToggles(menu as WatchUi.Menu2, keys as Array<String>, titles as Array) as Void {
        for (var i = 0; i < keys.size(); i++) {
            menu.addItem(new WatchUi.ToggleMenuItem(titles[i], null, keys[i], Settings.bool(keys[i], false), null));
        }
    }

    function choiceItem(key as String, title) as WatchUi.MenuItem {
        return new WatchUi.MenuItem(title, currentName(key), key, null);
    }

    function isColorKey(key as String) as Boolean {
        return colorRole(key) >= 0;
    }

    function colorRole(key as String) as Number {
        var keys = Catalog.COLOR_KEYS;
        for (var i = 0; i < keys.size(); i++) {
            if (keys[i].equals(key)) {
                return i;
            }
        }
        return -1;
    }

    function names(key as String) as Array {
        if (key.equals("theme")) {
            return Catalog.THEME_NAMES;
        }
        if (key.find("slot") == 0) {
            return Catalog.FIELD_NAMES;
        }
        if (key.find("gauge") == 0) {
            return Catalog.GAUGE_NAMES;
        }
        if (key.equals("hourStyle")) {
            return Catalog.HOURSTYLE_NAMES;
        }
        if (key.equals("minStyle")) {
            return Catalog.MINSTYLE_NAMES;
        }
        if (key.equals("wxSource")) {
            return Catalog.WXSOURCE_NAMES;
        }
        if (key.equals("wxInterval")) {
            return Catalog.WXINTERVAL_NAMES;
        }
        return Catalog.COLOR_NAMES;
    }

    function currentValue(key as String) as Number {
        var role = colorRole(key);
        if (role >= 0) {
            return Settings.palette()[role];
        }
        return Settings.num(key, 0);
    }

    function indexOf(key as String, value as Number) as Number {
        if (isColorKey(key)) {
            var values = Catalog.COLOR_VALUES;
            for (var i = 0; i < values.size(); i++) {
                if (values[i] == value) {
                    return i;
                }
            }
            return -1;
        }
        return value;
    }

    function currentName(key as String) as String? {
        var list = names(key);
        var idx = indexOf(key, currentValue(key));
        if (idx < 0 || idx >= list.size()) {
            return null;
        }
        return WatchUi.loadResource(list[idx]) as String;
    }

    function choiceMenu(key as String, title as String) as WatchUi.Menu2 {
        var list = names(key);
        var color = isColorKey(key);
        var focus = indexOf(key, currentValue(key));
        var menu = new WatchUi.Menu2({ :title => title, :focus => focus < 0 ? 0 : focus });
        for (var i = 0; i < list.size(); i++) {
            if (color) {
                var value = Catalog.COLOR_VALUES[i];
                menu.addItem(new WatchUi.IconMenuItem(list[i], null, value, new Swatch(value), null));
            } else {
                menu.addItem(new WatchUi.MenuItem(list[i], null, i, null));
            }
        }
        return menu;
    }

    function notifyChanged() as Void {
        (Application.getApp() as RoundApp).onSettingsChanged();
    }
}

class PropertyMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id instanceof Symbol) {
            WatchUi.pushView(SettingsMenu.submenu(id), new PropertyMenuDelegate(), WatchUi.SLIDE_LEFT);
        } else if (item instanceof WatchUi.ToggleMenuItem) {
            Application.Properties.setValue(id as String, item.isEnabled());
            SettingsMenu.notifyChanged();
        } else {
            var key = id as String;
            var title = item.getLabel();
            WatchUi.pushView(SettingsMenu.choiceMenu(key, title), new ChoiceDelegate(key, item), WatchUi.SLIDE_LEFT);
        }
    }
}

class ChoiceDelegate extends WatchUi.Menu2InputDelegate {
    private var _key as String;
    private var _parent as WatchUi.MenuItem;

    function initialize(key as String, parent as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _key = key;
        _parent = parent;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var value = item.getId() as Number;
        var role = SettingsMenu.colorRole(_key);
        if (role >= 0) {
            Settings.setColor(role, value);
        } else if (_key.equals("theme") && value == 0) {
            Settings.setColor(Settings.BG, Settings.palette()[Settings.BG]);
        } else {
            Application.Properties.setValue(_key, value);
        }
        _parent.setSubLabel(item.getLabel());
        SettingsMenu.notifyChanged();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class Swatch extends WatchUi.Drawable {
    private var _color as Number;

    function initialize(color as Number) {
        Drawable.initialize({});
        _color = color;
    }

    function draw(dc as Graphics.Dc) as Void {
        var r = (dc.getWidth() < dc.getHeight() ? dc.getWidth() : dc.getHeight()) / 2 - 3;
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(dc.getWidth() / 2, dc.getHeight() / 2, r + 1);
        dc.setColor(_color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(dc.getWidth() / 2, dc.getHeight() / 2, r);
    }
}
