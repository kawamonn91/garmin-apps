import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

//! 記録画面（390x390 の丸型を基準に、割合で配置する）
class RecordView extends WatchUi.View {
    private var _recorder as Recorder;
    private var _timer as Timer.Timer;

    function initialize(recorder as Recorder) {
        View.initialize();
        _recorder = recorder;
        _timer = new Timer.Timer();
    }

    function onShow() as Void {
        _timer.start(method(:onTick), 1000, true);
    }

    function onHide() as Void {
        _timer.stop();
    }

    function onTick() as Void {
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var center = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var info = Activity.getActivityInfo();
        var active = _recorder.hasSession();

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        drawStatus(dc, cx, h * 8 / 100, center);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var time = active && info != null ? info.timerTime : 0;
        dc.drawText(cx, h * 18 / 100, Graphics.FONT_SMALL, Format.duration(time), center);

        var speed = null as Float?;
        if (info != null) {
            speed = info.currentSpeed;
        }
        dc.drawText(cx, h * 38 / 100, Graphics.FONT_NUMBER_MEDIUM, speed == null ? "0" : Format.kmh(speed), center);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 53 / 100, Graphics.FONT_XTINY, "km/h", center);

        var metrics = _recorder.getTracker().getMetrics(active ? info : null);
        for (var i = 0; i < metrics.size(); i++) {
            var x = i % 2 == 0 ? w * 32 / 100 : w * 68 / 100;
            var y = i < 2 ? h * 61 / 100 : h * 78 / 100;
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, Graphics.FONT_XTINY, WatchUi.loadResource(metrics[i][0]) as String, center);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y + h * 8 / 100, Graphics.FONT_TINY, metrics[i][1], center);
        }
    }

    private function drawStatus(dc as Dc, x as Number, y as Number, justify as Number) as Void {
        var color = Graphics.COLOR_GREEN;
        var text = Rez.Strings.Ready;
        if (_recorder.isRecording()) {
            color = Graphics.COLOR_RED;
            text = Rez.Strings.Recording;
            var status = _recorder.getTracker().getStatus();
            if (status != null) {
                text = status;
            }
        } else if (_recorder.hasSession()) {
            color = Graphics.COLOR_YELLOW;
            text = Rez.Strings.Paused;
        }
        // 記録中かどうかは常に分かるようにし、GPS 待ちは色と文言で重ねて示す
        if (!_recorder.isGpsReady()) {
            color = Graphics.COLOR_ORANGE;
            if (!_recorder.hasSession()) {
                text = Rez.Strings.WaitingGps;
            } else if (_recorder.isRecording() && _recorder.getTracker().getStatus() == null) {
                text = Rez.Strings.RecordingNoGps;
            }
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, Graphics.FONT_XTINY, WatchUi.loadResource(text) as String, justify);
    }
}
