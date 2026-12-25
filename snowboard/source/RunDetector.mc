import Toybox.Lang;

//! ある時点の位置づけ（時刻は UNIX 秒、active は記録中の経過秒、距離は m）
class Mark {
    var time as Number;
    var active as Number;
    var distance as Float;

    function initialize(time as Number, active as Number, distance as Float) {
        self.time = time;
        self.active = active;
        self.distance = distance;
    }
}

//! 高度と速度の変化から、待機・滑走・リフトを見分ける。
//! GPS の高度は数 m 単位で揺れるので、ならしたうえで THRESHOLD 以上の上下だけを見る。
//! 切り替わりに気づくのは 15 m 動いた後なので、滑走の始まりと終わりは最高点・最低点までさかのぼる。
class RunDetector {
    enum State {
        STATE_WAIT,
        STATE_RUN,
        STATE_LIFT
    }

    enum Event {
        EVENT_NONE,
        EVENT_RUN_START,
        EVENT_RUN_END,
        EVENT_LIFT_START
    }

    private const THRESHOLD = 15.0; // m
    private const SMOOTHING = 0.2;
    private const RUN_SPEED = 2.0; // m/s。止まっている間の高度の揺れを滑走と数えない
    private const LIFT_SPEED = 1.0; // m/s。休憩中の高度の揺れをリフトと数えない
    private const TOP_MARGIN = 2.0; // m。最高点からこの範囲を離れたときを滑り出しとみなす
    private const BOTTOM_STEP = 1.0; // m。これ以上下がり続けている間を滑走とみなす
    private const MIN_DURATION = 10; // 秒。押し間違いの短い滑走は残さない

    private var _state as State = STATE_WAIT;
    private var _altitude as Float?;
    private var _high as Float = 0.0;
    private var _low as Float = 0.0;
    private var _bottom as Float = 0.0;
    private var _highMark as Mark = new Mark(0, 0, 0.0);
    private var _lowMark as Mark = new Mark(0, 0, 0.0);
    private var _start as Mark = new Mark(0, 0, 0.0);
    private var _topSpeed as Float = 0.0;
    private var _last as RunRecord?;

    function initialize() {
    }

    function getState() as State {
        return _state;
    }

    //! 滑走中の滑降高度（m）
    function getDescent() as Float {
        return _state == STATE_RUN ? _high - _low : 0.0;
    }

    //! 滑走中の最高速度（m/s）
    function getTopSpeed() as Float {
        return _state == STATE_RUN ? _topSpeed : 0.0;
    }

    //! 直前の EVENT_RUN_END で終わった滑走。短すぎて捨てたときは null
    function getLastRun() as RunRecord? {
        return _last;
    }

    function update(time as Number, active as Number, raw as Float, speed as Float, distance as Float) as Event {
        var now = new Mark(time, active, distance);
        var previous = _altitude;
        if (previous == null) {
            _altitude = raw;
            resetHigh(raw, now);
            resetLow(raw, now);
            return EVENT_NONE;
        }
        var altitude = previous + (raw - previous) * SMOOTHING;
        _altitude = altitude;

        if (speed > _topSpeed) {
            _topSpeed = speed;
        }
        if (altitude < _low) {
            _low = altitude;
        }
        if (altitude < _bottom - BOTTOM_STEP) {
            _bottom = altitude;
            _lowMark = now;
        }
        var climbed = altitude - _low >= THRESHOLD && speed >= LIFT_SPEED;

        if (_state == STATE_RUN) {
            if (climbed) {
                finish(_lowMark);
                enterLift(altitude, now);
                return EVENT_RUN_END;
            }
            return EVENT_NONE;
        }

        if (altitude > _high) {
            _high = altitude;
        }
        if (altitude >= _high - TOP_MARGIN) {
            _highMark = now;
            _topSpeed = speed;
        }
        if (_high - altitude >= THRESHOLD && speed >= RUN_SPEED) {
            enterRun(_highMark);
            resetLow(altitude, now);
            return EVENT_RUN_START;
        }
        if (_state == STATE_WAIT && climbed) {
            _state = STATE_LIFT;
            return EVENT_LIFT_START;
        }
        return EVENT_NONE;
    }

    //! ボタンでの切り替え。以後の自動判定は、この時点の高度からやり直す
    function toggle(time as Number, active as Number, distance as Float) as Event {
        var now = new Mark(time, active, distance);
        var altitude = currentAltitude();
        if (_state == STATE_RUN) {
            finish(now);
            enterLift(altitude, now);
            return EVENT_RUN_END;
        }
        resetHigh(altitude, now);
        resetLow(altitude, now);
        enterRun(now);
        return EVENT_RUN_START;
    }

    //! 保存前の見込み計算（状態や履歴は変えない）
    function previewStop(active as Number, distance as Float) as RunRecord? {
        if (_state != STATE_RUN) {
            return null;
        }
        return buildRun(new Mark(0, active, distance));
    }

    //! 記録の終わり。滑走の途中なら、そこまでを 1 本にする
    function stop(time as Number, active as Number, distance as Float) as Event {
        if (_state != STATE_RUN) {
            return EVENT_NONE;
        }
        finish(new Mark(time, active, distance));
        _state = STATE_WAIT;
        return EVENT_RUN_END;
    }

    private function currentAltitude() as Float {
        var altitude = _altitude;
        return altitude == null ? 0.0 : altitude;
    }

    private function enterRun(start as Mark) as Void {
        _state = STATE_RUN;
        _start = start;
    }

    private function enterLift(altitude as Float, now as Mark) as Void {
        _state = STATE_LIFT;
        resetHigh(altitude, now);
        resetLow(altitude, now);
    }

    private function resetHigh(altitude as Float, now as Mark) as Void {
        _high = altitude;
        _highMark = now;
        _topSpeed = 0.0;
    }

    private function resetLow(altitude as Float, now as Mark) as Void {
        _low = altitude;
        _bottom = altitude;
        _lowMark = now;
    }

    private function buildRun(end as Mark) as RunRecord? {
        var duration = end.active - _start.active;
        if (duration < MIN_DURATION) {
            return null;
        }
        var dist = end.distance - _start.distance;
        var descent = _high - _low;
        return new RunRecord(
            _start.time,
            duration,
            dist < 0.0 ? 0.0 : dist,
            descent < 0.0 ? 0.0 : descent,
            _topSpeed
        );
    }

    private function finish(end as Mark) as Void {
        _last = buildRun(end);
    }
}
