import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.FitContributor;
import Toybox.Lang;

function createTracker() as Tracker {
    return new SnowboardTracker();
}

class SnowboardTracker extends Tracker {
    private var _detector as RunDetector;
    private var _runsField as FitContributor.Field?;
    private var _descentField as FitContributor.Field?;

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
        _runsField = session.createField("runs", 0, FitContributor.DATA_TYPE_UINT16,
            {:mesgType => FitContributor.MESG_TYPE_SESSION, :units => "runs"});
        _descentField = session.createField("descent", 1, FitContributor.DATA_TYPE_UINT16,
            {:mesgType => FitContributor.MESG_TYPE_SESSION, :units => "m"});
        writeFields();
    }

    //! 滑走とリフトの境目でラップを区切る
    function onSample(timeMs as Number, speed as Float?, altitude as Float?) as Boolean {
        if (altitude == null) {
            return false;
        }
        var event = _detector.update(altitude, speed == null ? 0.0 : speed);
        writeFields();
        return event != RunDetector.EVENT_NONE;
    }

    function getMetrics(info as Activity.Info?) as Array<Metric> {
        var maxSpeed = info == null ? null : info.maxSpeed;
        var heartRate = info == null ? null : info.currentHeartRate;
        return [
            [Rez.Strings.Runs, _detector.getRuns().toString()],
            [Rez.Strings.MaxSpeed, Format.kmh(maxSpeed)],
            [Rez.Strings.Descent, _detector.getDescent().format("%.0f") + " m"],
            [Rez.Strings.HeartRate, heartRate == null ? Format.EMPTY : heartRate.toString()]
        ] as Array<Metric>;
    }

    private function writeFields() as Void {
        var runs = _runsField;
        var descent = _descentField;
        if (runs != null && descent != null) {
            runs.setData(_detector.getRuns());
            descent.setData(_detector.getDescent().toNumber());
        }
    }
}
