import Toybox.Attention;
import Toybox.Lang;
import Toybox.WatchUi;

//! 記録画面の操作。誤タップで止まらないよう、開始・停止は物理ボタンだけで受ける
class RecordDelegate extends WatchUi.BehaviorDelegate {
    private var _recorder as Recorder;

    function initialize(recorder as Recorder) {
        BehaviorDelegate.initialize();
        _recorder = recorder;
    }

    function onKey(event as WatchUi.KeyEvent) as Boolean {
        if (event.getKey() != WatchUi.KEY_ENTER) {
            return false;
        }
        if (_recorder.isRecording()) {
            _recorder.pause();
            buzz();
            openMenu();
        } else if (_recorder.start()) {
            buzz();
        }
        WatchUi.requestUpdate();
        return true;
    }

    //! 下のボタン。右スワイプも onBack になるので、押したときだけ届くこちらで受ける
    function onKeyPressed(event as WatchUi.KeyEvent) as Boolean {
        if (event.getKey() == WatchUi.KEY_ESC && _recorder.pressLap()) {
            buzz();
            WatchUi.requestUpdate();
            return true;
        }
        return false;
    }

    function onNextPage() as Boolean {
        return openDetail();
    }

    function onPreviousPage() as Boolean {
        return openDetail();
    }

    private function openDetail() as Boolean {
        var tracker = _recorder.getTracker();
        if (tracker.getDetailLabel() == null) {
            return false;
        }
        tracker.openDetail();
        return true;
    }

    //! 記録中は戻るを無視し、一時停止中はメニューを出す。記録前だけアプリを閉じる
    function onBack() as Boolean {
        if (!_recorder.hasSession()) {
            return false;
        }
        if (!_recorder.isRecording()) {
            openMenu();
        }
        return true;
    }

    private function buzz() as Void {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(50, 200)] as Array<Attention.VibeProfile>);
        }
    }

    private function openMenu() as Void {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.Paused});
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.Resume, null, :resume, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.Save, null, :save, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.Discard, null, :discard, null));
        var detail = _recorder.getTracker().getDetailLabel();
        if (detail != null) {
            menu.addItem(new WatchUi.MenuItem(detail, null, :detail, null));
        }
        WatchUi.pushView(menu, new PauseMenuDelegate(_recorder), WatchUi.SLIDE_UP);
    }
}

class PauseMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _recorder as Recorder;

    function initialize(recorder as Recorder) {
        Menu2InputDelegate.initialize();
        _recorder = recorder;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        if (id == :resume) {
            _recorder.start();
        } else if (id == :save) {
            var saved = _recorder.save(createTracker());
            WatchUi.showToast(saved ? Rez.Strings.Saved : Rez.Strings.SaveFailed, null);
        } else if (id == :detail) {
            _recorder.getTracker().openDetail();
        } else if (id == :discard) {
            var message = WatchUi.loadResource(Rez.Strings.DiscardConfirm) as String;
            WatchUi.pushView(new WatchUi.Confirmation(message), new DiscardDelegate(_recorder), WatchUi.SLIDE_UP);
        }
    }
}

class DiscardDelegate extends WatchUi.ConfirmationDelegate {
    private var _recorder as Recorder;

    function initialize(recorder as Recorder) {
        ConfirmationDelegate.initialize();
        _recorder = recorder;
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES) {
            _recorder.discard(createTracker());
        }
        return true;
    }
}
