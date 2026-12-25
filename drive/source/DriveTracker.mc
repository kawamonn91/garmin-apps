import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.FitContributor;
import Toybox.Lang;

function createTracker() as Tracker {
    return new DriveTracker();
}

class DriveTracker extends Tracker {
    private var _detector as HardEventDetector;
    private var _brakesField as FitContributor.Field?;
    private var _accelsField as FitContributor.Field?;

    function initialize() {
        Tracker.initialize();
        _detector = new HardEventDetector();
    }

    function getSport() as Activity.Sport {
        return Activity.SPORT_DRIVING;
    }

    function getName() as String {
        return "Drive";
    }

    function createFields(session as ActivityRecording.Session) as Void {
        _brakesField = session.createField("hard_brakes", 0, FitContributor.DATA_TYPE_UINT16,
            {:mesgType => FitContributor.MESG_TYPE_SESSION, :units => "times"});
        _accelsField = session.createField("hard_accels", 1, FitContributor.DATA_TYPE_UINT16,
            {:mesgType => FitContributor.MESG_TYPE_SESSION, :units => "times"});
        writeFields();
    }

    function onSample(timeMs as Number, timerSec as Number, speed as Float?, altitude as Float?, distance as Float?) as Boolean {
        if (speed != null) {
            _detector.update(timeMs, speed);
            writeFields();
        }
        return false;
    }

    function onPause() as Void {
        _detector.reset();
    }

    function getMetrics(info as Activity.Info?) as Array<Metric> {
        var distance = info == null ? null : info.elapsedDistance;
        var heartRate = info == null ? null : info.currentHeartRate;
        return [
            [Rez.Strings.Distance, Format.km(distance)],
            [Rez.Strings.HeartRate, heartRate == null ? Format.EMPTY : heartRate.toString()],
            [Rez.Strings.Brake, _detector.getBrakes().toString()],
            [Rez.Strings.Accel, _detector.getAccels().toString()]
        ] as Array<Metric>;
    }

    private function writeFields() as Void {
        var brakes = _brakesField;
        var accels = _accelsField;
        if (brakes != null && accels != null) {
            brakes.setData(_detector.getBrakes());
            accels.setData(_detector.getAccels());
        }
    }
}
