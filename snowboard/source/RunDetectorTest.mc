import Toybox.Lang;
import Toybox.Test;

(:test)
module RunDetectorTest {
    //! from から to まで 1 秒に step m ずつ動かし、起きた区切りの数を返す
    function move(detector as RunDetector, from as Float, to as Float, step as Float, speed as Float) as Number {
        var events = 0;
        var count = ((to - from).abs() / step).toNumber();
        var sign = to > from ? 1.0 : -1.0;
        for (var i = 1; i <= count; i++) {
            if (detector.update(from + sign * step * i, speed) != RunDetector.EVENT_NONE) {
                events += 1;
            }
        }
        return events;
    }

    (:test)
    function countsRunsBetweenLifts(logger as Test.Logger) as Boolean {
        var detector = new RunDetector();
        detector.update(1000.0, 0.0);
        move(detector, 1000.0, 1300.0, 2.0, 3.0); // リフト
        move(detector, 1300.0, 1000.0, 3.0, 10.0); // 1 本目
        move(detector, 1000.0, 1300.0, 2.0, 3.0);
        move(detector, 1300.0, 1000.0, 3.0, 10.0); // 2 本目
        var descent = detector.getDescent();
        logger.debug("runs=" + detector.getRuns() + " descent=" + descent);
        return detector.getRuns() == 2 && descent > 540.0 && descent <= 600.0;
    }

    (:test)
    function ignoresSmallAltitudeNoise(logger as Test.Logger) as Boolean {
        var detector = new RunDetector();
        for (var i = 0; i < 600; i++) {
            detector.update(i % 2 == 0 ? 1008.0 : 992.0, 5.0);
        }
        return detector.getRuns() == 0;
    }

    (:test)
    function ignoresDriftWhileStanding(logger as Test.Logger) as Boolean {
        var detector = new RunDetector();
        detector.update(1000.0, 0.0);
        move(detector, 1000.0, 960.0, 0.5, 0.0);
        return detector.getRuns() == 0;
    }

    (:test)
    function splitsLapAtBothEnds(logger as Test.Logger) as Boolean {
        var detector = new RunDetector();
        detector.update(1300.0, 0.0);
        var events = move(detector, 1300.0, 1000.0, 3.0, 10.0);
        events += move(detector, 1000.0, 1300.0, 2.0, 3.0);
        return events == 2;
    }
}
