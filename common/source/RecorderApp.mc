import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! 両アプリ共通の入口。createTracker() は各アプリ側で定義する
class RecorderApp extends Application.AppBase {
    private var _recorder as Recorder;

    function initialize() {
        AppBase.initialize();
        _recorder = new Recorder(createTracker());
    }

    function onStart(state as Dictionary?) as Void {
        _recorder.enableSensors();
    }

    //! 記録の途中で閉じられても、失わないように保存する
    function onStop(state as Dictionary?) as Void {
        if (_recorder.hasSession()) {
            _recorder.save(createTracker());
        }
        _recorder.disableSensors();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        return [new RecordView(_recorder), new RecordDelegate(_recorder)];
    }
}
