import Toybox.Lang;
import Toybox.Test;

(:test)
module HardEventDetectorTest {
    //! 1 秒ごとの速度（m/s）を順に与える
    function feed(speeds as Array<Float>) as HardEventDetector {
        var detector = new HardEventDetector();
        for (var i = 0; i < speeds.size(); i++) {
            detector.update(i * 1000, speeds[i]);
        }
        return detector;
    }

    (:test)
    function countsOneLongBrakeOnce(logger as Test.Logger) as Boolean {
        var detector = feed([20.0, 20.0, 15.0, 10.0, 5.0, 0.0, 0.0] as Array<Float>);
        return detector.getBrakes() == 1 && detector.getAccels() == 0;
    }

    (:test)
    function separatesBrakeAndAccel(logger as Test.Logger) as Boolean {
        var detector = feed([10.0, 5.0, 5.0, 9.0, 9.0, 4.0] as Array<Float>);
        return detector.getBrakes() == 2 && detector.getAccels() == 1;
    }

    (:test)
    function ignoresGentleDriving(logger as Test.Logger) as Boolean {
        var detector = feed([0.0, 2.0, 4.0, 6.0, 8.0, 6.0, 4.0, 2.0, 0.0] as Array<Float>);
        return detector.getBrakes() == 0 && detector.getAccels() == 0;
    }

    (:test)
    function ignoresGapInSignal(logger as Test.Logger) as Boolean {
        var detector = new HardEventDetector();
        detector.update(0, 25.0);
        detector.update(10000, 0.0);
        return detector.getBrakes() == 0;
    }

    (:test)
    function countsOppositeReversalWithoutGap(logger as Test.Logger) as Boolean {
        var brakeThenAccel = feed([20.0, 15.0, 20.0] as Array<Float>);
        var accelThenBrake = feed([10.0, 15.0, 10.0] as Array<Float>);
        return brakeThenAccel.getBrakes() == 1 && brakeThenAccel.getAccels() == 1
            && accelThenBrake.getBrakes() == 1 && accelThenBrake.getAccels() == 1;
    }

    (:test)
    function resetClearsPreviousSample(logger as Test.Logger) as Boolean {
        var detector = new HardEventDetector();
        detector.update(0, 25.0);
        detector.reset();
        detector.update(1000, 0.0);
        return detector.getBrakes() == 0 && detector.getAccels() == 0;
    }
}
