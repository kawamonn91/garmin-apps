import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.Time;

function createTracker() as Tracker {
    return new SnowboardTracker();
}

class SnowboardTracker extends Tracker {
    private var _detector as RunDetector;
    private var _startedAt as Number = 0;
    private var _runs as Array<RunRecord> = [] as Array<RunRecord>; // この記録で終わった滑走
    private var _runsField as FitContributor.Field?;
    private var _descentField as FitContributor.Field?;
    private var _lapRunField as FitContributor.Field?;
    private var _lapDescentField as FitContributor.Field?;

    function initialize() {
        Tracker.initialize();
        _detector = new RunDetector();
    }

    function getSport() as Activity.Sport {
        return Activity.SPORT_SNOWBOARDING;
    }

    function getName() as String {
        return "Snowboard";
    }

    function createFields(session as ActivityRecording.Session) as Void {
        _startedAt = Time.now().value();
        _runsField = session.createField("runs", 0, FitContributor.DATA_TYPE_UINT16,
            {:mesgType => FitContributor.MESG_TYPE_SESSION, :units => "runs"});
        _descentField = session.createField("descent", 1, FitContributor.DATA_TYPE_UINT16,
            {:mesgType => FitContributor.MESG_TYPE_SESSION, :units => "m"});
        // ラップごとの滑走番号（リフトと待機は 0）と滑降高度
        _lapRunField = session.createField("run_no", 2, FitContributor.DATA_TYPE_UINT16,
            {:mesgType => FitContributor.MESG_TYPE_LAP, :units => ""});
        _lapDescentField = session.createField("run_descent", 3, FitContributor.DATA_TYPE_UINT16,
            {:mesgType => FitContributor.MESG_TYPE_LAP, :units => "m"});
        writeTotals();
        writeLap(0, 0.0);
    }

    function onSample(timeMs as Number, timerSec as Number, speed as Float?, altitude as Float?, distance as Float?) as Boolean {
        if (altitude == null) {
            return false;
        }
        return handle(_detector.update(Time.now().value(), timerSec, altitude,
            speed == null ? 0.0 : speed, distance == null ? 0.0 : distance));
    }

    //! 下のボタン: 滑走とリフトを手動で切り替える
    function onLapButton(timerSec as Number, distance as Float?) as Boolean {
        return handle(_detector.toggle(Time.now().value(), timerSec, distance == null ? 0.0 : distance));
    }

    function onBeforeSave(timerSec as Number, distance as Float?) as Void {
        var run = _detector.previewStop(timerSec, distance == null ? 0.0 : distance);
        if (run != null) {
            writeLap(_runs.size() + 1, run.descent);
            writeTotalsWithExtra(1, run.descent);
        } else {
            writeLap(0, 0.0);
            writeTotals();
        }
    }

    function onSaved(timerSec as Number, distance as Float?) as Void {
        // session.save() 後は FIT フィールドへの setData() が無効になるため、ログ保存のみ行う
        if (_detector.stop(Time.now().value(), timerSec, distance == null ? 0.0 : distance) == RunDetector.EVENT_RUN_END) {
            var run = _detector.getLastRun();
            if (run != null) {
                RunLog.add(run);
                _runs.add(run);
            }
        }
    }

    function onDiscard() as Void {
        RunLog.removeSince(_startedAt);
    }

    function getStatus() as ResourceId? {
        switch (_detector.getState()) {
            case RunDetector.STATE_RUN:
                return Rez.Strings.OnRun;
            case RunDetector.STATE_LIFT:
                return Rez.Strings.OnLift;
            default:
                return null;
        }
    }

    function getDetailLabel() as ResourceId? {
        return Rez.Strings.RunList;
    }

    function openDetail() as Void {
        RunList.open(self);
    }

    //! 一覧で削除された分を反映する
    function refresh() as Void {
        _runs = _startedAt == 0 ? [] as Array<RunRecord> : RunLog.since(_startedAt);
        writeTotals();
    }

    //! 滑走中は今の 1 本、それ以外は直前の 1 本を出す
    function getMetrics(info as Activity.Info?) as Array<Metric> {
        var heartRate = info == null ? null : info.currentHeartRate;
        var running = _detector.getState() == RunDetector.STATE_RUN;
        var number = _runs.size();
        var topSpeed = null as Float?;
        var descent = null as Float?;
        if (running) {
            number += 1;
            topSpeed = _detector.getTopSpeed();
            descent = _detector.getDescent();
        } else if (number > 0) {
            topSpeed = _runs[number - 1].topSpeed;
            descent = _runs[number - 1].descent;
        }
        return [
            [Rez.Strings.Runs, number.toString()],
            [Rez.Strings.RunTopSpeed, Format.kmh(topSpeed)],
            [Rez.Strings.RunDescent, descent == null ? Format.EMPTY : descent.format("%.0f") + " m"],
            [Rez.Strings.HeartRate, heartRate == null ? Format.EMPTY : heartRate.toString()]
        ] as Array<Metric>;
    }

    //! 切り替わりを記録に反映する。ラップを区切るときは true
    private function handle(event as RunDetector.Event) as Boolean {
        if (event == RunDetector.EVENT_RUN_END) {
            var run = _detector.getLastRun();
            if (run == null) {
                writeLap(0, 0.0);
            } else {
                RunLog.add(run);
                _runs.add(run);
                writeLap(_runs.size(), run.descent);
                writeTotals();
            }
            return true;
        }
        if (event == RunDetector.EVENT_RUN_START) {
            writeLap(0, 0.0); // ここで閉じるラップはリフトか待機
            return true;
        }
        if (_detector.getState() == RunDetector.STATE_RUN) {
            writeLap(_runs.size() + 1, _detector.getDescent());
        } else {
            writeLap(0, 0.0);
        }
        return false;
    }

    private function writeLap(number as Number, descent as Float) as Void {
        var runField = _lapRunField;
        var descentField = _lapDescentField;
        if (runField != null && descentField != null) {
            runField.setData(number);
            descentField.setData(descent < 0.0 ? 0 : descent.toNumber());
        }
    }

    private function writeTotals() as Void {
        writeTotalsWithExtra(0, 0.0);
    }

    private function writeTotalsWithExtra(extraRuns as Number, extraDescent as Float) as Void {
        var runs = _runsField;
        var descent = _descentField;
        if (runs != null && descent != null) {
            var total = extraDescent < 0.0 ? 0.0 : extraDescent;
            for (var i = 0; i < _runs.size(); i++) {
                total += _runs[i].descent;
            }
            runs.setData(_runs.size() + extraRuns);
            descent.setData(total < 0.0 ? 0 : total.toNumber());
        }
    }
}
