import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Sensor;
import Toybox.System;
import Toybox.WatchUi;

//! 記録の開始・一時停止・保存と、GPS の受け取りを受け持つ
class Recorder {
    private var _tracker as Tracker;
    private var _session as ActivityRecording.Session?;
    private var _quality as Number = 0;
    private var _lastTimerSec as Number = 0;

    function initialize(tracker as Tracker) {
        _tracker = tracker;
    }

    function enableSensors() as Void {
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
        Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
    }

    function disableSensors() as Void {
        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
        Sensor.setEnabledSensors([] as Array<Sensor.SensorType>);
    }

    function getTracker() as Tracker {
        return _tracker;
    }

    function hasSession() as Boolean {
        return _session != null;
    }

    function isRecording() as Boolean {
        var session = _session;
        return session != null && session.isRecording();
    }

    function isGpsReady() as Boolean {
        return _quality >= Position.QUALITY_USABLE;
    }

    //! 開始または再開
    function start() as Boolean {
        var session = _session;
        if (session == null) {
            session = ActivityRecording.createSession({
                :name => _tracker.getName(),
                :sport => _tracker.getSport(),
                :subSport => Activity.SUB_SPORT_GENERIC
            });
            _tracker.createFields(session);
            _session = session;
        }
        return session.start();
    }

    function pause() as Void {
        var session = _session;
        if (session != null && session.isRecording()) {
            session.stop();
            _tracker.onPause();
        }
    }

    //! 記録中の下ボタン。区切りとして扱われたら true
    function pressLap() as Boolean {
        var session = _session;
        if (session == null || !session.isRecording() || !_tracker.onLapButton(getTimerSec(), getDistance())) {
            return false;
        }
        session.addLap();
        return true;
    }

    private function getDistance() as Float? {
        var info = Activity.getActivityInfo();
        if (info == null) {
            return null;
        }
        return info.elapsedDistance;
    }

    private function getTimerSec() as Number {
        var info = Activity.getActivityInfo();
        if (info != null) {
            var timerTime = info.timerTime;
            if (timerTime != null) {
                _lastTimerSec = timerTime / 1000;
            }
        }
        return _lastTimerSec;
    }

    //! 保存できたら true。失敗したときは記録を手放さず、やり直せるようにする
    function save(next as Tracker) as Boolean {
        var session = _session;
        if (session == null) {
            return false;
        }
        var timerSec = getTimerSec();
        var distance = getDistance();
        _tracker.onBeforeSave(timerSec, distance);
        pause();
        if (!session.save()) {
            return false;
        }
        _tracker.onSaved(timerSec, distance);
        _session = null;
        _lastTimerSec = 0;
        _tracker = next;
        return true;
    }

    function discard(next as Tracker) as Void {
        var session = _session;
        if (session != null) {
            pause();
            session.discard();
            _tracker.onDiscard();
        }
        _session = null;
        _lastTimerSec = 0;
        _tracker = next;
    }

    function onPosition(info as Position.Info) as Void {
        _quality = info.accuracy as Number;
        var session = _session;
        if (session == null || !session.isRecording() || !isGpsReady()) {
            return;
        }
        var activity = Activity.getActivityInfo();
        var altitude = activity != null && activity.altitude != null ? activity.altitude : info.altitude;
        if (_tracker.onSample(System.getTimer(), getTimerSec(), info.speed, altitude, getDistance())) {
            session.addLap();
        }
        WatchUi.requestUpdate();
    }
}
