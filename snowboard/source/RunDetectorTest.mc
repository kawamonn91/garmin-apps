import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

//! 1 秒ごとの動きを作って判定にかける
(:test)
class Slope {
    var detector as RunDetector = new RunDetector();
    var time as Number = 1000;
    var active as Number = 0;
    var altitude as Float = 1000.0;
    var distance as Float = 0.0;
    var noise as Float = 0.0;
    var runs as Array<RunRecord> = [] as Array<RunRecord>;

    function initialize() {
    }

    function move(seconds as Number, climb as Float, speed as Float) as Void {
        for (var i = 0; i < seconds; i++) {
            time += 1;
            active += 1;
            altitude += climb;
            distance += speed;
            var wobble = noise * Math.sin(time * 0.7).toFloat();
            collect(detector.update(time, active, altitude + wobble, speed, distance));
        }
    }

    function pause(seconds as Number) as Void {
        time += seconds;
    }

    function press() as Void {
        collect(detector.toggle(time, active, distance));
    }

    private function collect(event as RunDetector.Event) as Void {
        var run = detector.getLastRun();
        if (event == RunDetector.EVENT_RUN_END && run != null) {
            runs.add(run);
        }
    }
}

(:test)
module RunDetectorTest {
    (:test)
    function separatesRunsAndLifts(logger as Test.Logger) as Boolean {
        var slope = new Slope();
        slope.noise = 3.0;
        for (var i = 0; i < 3; i++) {
            slope.move(150, 2.0, 4.0); // リフト
            slope.move(30, 0.0, 0.0); // 降り場で準備
            slope.move(100, -3.0, 12.0); // 滑走
            slope.move(60, 0.0, 0.3); // リフト待ち
        }
        slope.move(60, 2.0, 4.0);
        for (var i = 0; i < slope.runs.size(); i++) {
            var run = slope.runs[i];
            logger.debug("時間=" + run.duration + " 滑降=" + run.descent + " 距離=" + run.distance);
            if ((run.descent - 300.0).abs() > 15.0 || (run.duration - 100).abs() > 20 || run.topSpeed != 12.0) {
                return false;
            }
        }
        return slope.runs.size() == 3 && slope.detector.getState() == RunDetector.STATE_LIFT;
    }

    (:test)
    function keepsOneRunAcrossRest(logger as Test.Logger) as Boolean {
        var slope = new Slope();
        slope.noise = 3.0;
        slope.move(50, -3.0, 12.0);
        slope.move(300, 0.0, 0.0); // コース脇で休憩
        slope.move(50, -3.0, 12.0);
        slope.move(60, 2.0, 4.0);
        return slope.runs.size() == 1;
    }

    (:test)
    function ignoresDipOnLift(logger as Test.Logger) as Boolean {
        var slope = new Slope();
        slope.move(60, 2.0, 4.0);
        slope.move(5, -2.0, 4.0); // 途中で 10 m 下がるゴンドラ
        slope.move(60, 2.0, 4.0);
        return slope.runs.size() == 0 && slope.detector.getState() == RunDetector.STATE_LIFT;
    }

    (:test)
    function ignoresDriftWhileStanding(logger as Test.Logger) as Boolean {
        var slope = new Slope();
        slope.move(80, -0.5, 0.0);
        slope.move(80, 0.5, 0.0);
        return slope.detector.getState() == RunDetector.STATE_WAIT;
    }

    (:test)
    function buttonMarksShortRun(logger as Test.Logger) as Boolean {
        var slope = new Slope();
        slope.move(5, 0.0, 0.0);
        slope.press();
        slope.move(20, -0.5, 5.0); // 自動では拾えない 10 m の斜面
        slope.press();
        return slope.runs.size() == 1 && slope.runs[0].duration == 20 && slope.runs[0].distance == 100.0;
    }

    (:test)
    function dropsAccidentalPress(logger as Test.Logger) as Boolean {
        var slope = new Slope();
        slope.move(5, 0.0, 0.0);
        slope.press();
        slope.move(3, 0.0, 0.0);
        slope.press();
        return slope.runs.size() == 0;
    }

    (:test)
    function autoContinuesAfterButton(logger as Test.Logger) as Boolean {
        var slope = new Slope();
        slope.move(60, 2.0, 4.0);
        slope.press(); // 滑り出しで押す
        slope.move(60, -3.0, 12.0);
        slope.move(60, 2.0, 4.0); // 押し忘れてもリフトで区切る
        return slope.runs.size() == 1 && slope.detector.getState() == RunDetector.STATE_LIFT;
    }

    (:test)
    function excludesPausedTimeFromRunDuration(logger as Test.Logger) as Boolean {
        var slope = new Slope();
        slope.move(5, 0.0, 0.0);
        slope.press();
        slope.move(30, -2.0, 10.0);
        slope.pause(300); // 一時停止中は滑走時間に含めない
        slope.move(20, -2.0, 10.0);
        slope.press();
        return slope.runs.size() == 1 && slope.runs[0].duration == 50;
    }

    (:test)
    function previewStopDoesNotMutateState(logger as Test.Logger) as Boolean {
        var slope = new Slope();
        slope.move(5, 0.0, 0.0);
        slope.press();
        slope.move(30, -2.0, 10.0);
        var preview = slope.detector.previewStop(slope.active, slope.distance);
        return preview != null && preview.duration == 30 && slope.detector.getState() == RunDetector.STATE_RUN;
    }
}

(:test)
module RunLogTest {
    (:test)
    function storesAndRemoves(logger as Test.Logger) as Boolean {
        RunLog.store([] as Array<RunRecord>);
        for (var i = 0; i < 103; i++) {
            RunLog.add(new RunRecord(1000 + i, 60, 500.0, 120.5, 13.5));
        }
        RunLog.remove(1102);
        var runs = RunLog.load();
        var last = runs[runs.size() - 1];
        var ok = runs.size() == 99 && runs[0].start == 1003 && last.start == 1101 && last.descent == 120.5;
        RunLog.removeSince(1050);
        ok = ok && RunLog.load().size() == 47 && RunLog.since(1049).size() == 1;
        RunLog.store([] as Array<RunRecord>);
        return ok;
    }
}
