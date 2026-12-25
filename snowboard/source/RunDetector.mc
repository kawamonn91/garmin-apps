import Toybox.Lang;

//! 高度の変化から、滑走とリフトを見分ける。
//! GPS の高度は数 m 単位で揺れるので、ならしたうえで THRESHOLD 以上の上下だけを見る。
class RunDetector {
    enum Event {
        EVENT_NONE,
        EVENT_RUN_START,
        EVENT_RUN_END
    }

    private const THRESHOLD = 15.0; // m
    private const SMOOTHING = 0.2;
    private const MIN_SPEED = 2.0; // m/s。止まっている間の高度の揺れを滑走と数えない

    private var _altitude as Float?;
    private var _extreme as Float = 0.0; // 滑走中は最低点、それ以外は最高点
    private var _runTop as Float = 0.0;
    private var _finished as Float = 0.0;
    private var _inRun as Boolean = false;
    private var _runs as Number = 0;

    function initialize() {
    }

    function getRuns() as Number {
        return _runs;
    }

    //! 滑り降りた高度の合計（m）
    function getDescent() as Float {
        return _inRun ? _finished + (_runTop - _extreme) : _finished;
    }

    function update(raw as Float, speed as Float) as Event {
        var previous = _altitude;
        if (previous == null) {
            _altitude = raw;
            _extreme = raw;
            return EVENT_NONE;
        }
        var altitude = previous + (raw - previous) * SMOOTHING;
        _altitude = altitude;

        if (_inRun) {
            if (altitude < _extreme) {
                _extreme = altitude;
            } else if (altitude - _extreme >= THRESHOLD) {
                _finished += _runTop - _extreme;
                _inRun = false;
                _extreme = altitude;
                return EVENT_RUN_END;
            }
        } else if (altitude > _extreme) {
            _extreme = altitude;
        } else if (_extreme - altitude >= THRESHOLD && speed >= MIN_SPEED) {
            _inRun = true;
            _runs += 1;
            _runTop = _extreme;
            _extreme = altitude;
            return EVENT_RUN_START;
        }
        return EVENT_NONE;
    }
}
