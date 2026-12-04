import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

(:background)
class RoundApp extends Application.AppBase {
    private var _view = null;

    function initialize() {
        AppBase.initialize();
    }

    (:typecheck(disableBackgroundCheck))
    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var view = Settings.bool("live", false) ? new LiveFaceView() : new FaceView();
        _view = view;
        view.reloadSettings();
        return [view, new FaceDelegate(view)];
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new WeatherService()];
    }

    (:typecheck(disableBackgroundCheck))
    function onBackgroundData(data as Application.PersistableType) as Void {
        WeatherRepo.storeSwiss(data);
        WatchUi.requestUpdate();
    }

    (:typecheck(disableBackgroundCheck))
    function onSettingsChanged() as Void {
        if (_view != null) {
            (_view as FaceView).reloadSettings();
        }
    }

    (:typecheck(disableBackgroundCheck))
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        return SettingsMenu.root();
    }
}
