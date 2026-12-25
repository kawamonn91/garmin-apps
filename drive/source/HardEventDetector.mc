import Toybox.Lang;

//! GPS の速度の変化から、急ブレーキと急加速を数える
class HardEventDetector {
    private const LIMIT = 3.0; // m/s^2（約 0.3 G）
    private const RELEASE = 1.5; // ここまで収まるまでは同じ 1 回とみなす
    private const MIN_INTERVAL = 500; // ms
    private const MAX_INTERVAL = 3000; // ms。トンネルなどで途切れた後の差は使わない

    private var _lastTime as Number?;
    private var _lastSpeed as Float = 0.0;
    private var _activeDir as Number = 0; // -1: 急ブレーキ中, 0: 待機, 1: 急加速中
    private var _brakes as Number = 0;
    private var _accels as Number = 0;

    function initialize() {
    }

    function reset() as Void {
        _lastTime = null;
        _activeDir = 0;
    }

    function getBrakes() as Number {
        return _brakes;
    }

    function getAccels() as Number {
        return _accels;
    }

    function update(timeMs as Number, speed as Float) as Void {
        var lastTime = _lastTime;
        if (lastTime != null) {
            var elapsed = timeMs - lastTime;
            if (elapsed >= 0 && elapsed < MIN_INTERVAL) {
                return;
            }
            if (elapsed > 0 && elapsed <= MAX_INTERVAL) {
                judge((speed - _lastSpeed) * 1000.0 / elapsed);
            } else {
                _activeDir = 0;
            }
        }
        _lastTime = timeMs;
        _lastSpeed = speed;
    }

    private function judge(acceleration as Float) as Void {
        if (_activeDir < 0) {
            if (acceleration >= LIMIT) {
                _accels += 1;
                _activeDir = 1;
            } else if (acceleration.abs() <= RELEASE) {
                _activeDir = 0;
            }
        } else if (_activeDir > 0) {
            if (acceleration <= -LIMIT) {
                _brakes += 1;
                _activeDir = -1;
            } else if (acceleration.abs() <= RELEASE) {
                _activeDir = 0;
            }
        } else if (acceleration <= -LIMIT) {
            _brakes += 1;
            _activeDir = -1;
        } else if (acceleration >= LIMIT) {
            _accels += 1;
            _activeDir = 1;
        }
    }
}
