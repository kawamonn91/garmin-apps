import Toybox.Lang;

//! 表示用の整形
module Format {
    const EMPTY = "--";

    function duration(ms as Number?) as String {
        var total = ms == null ? 0 : ms / 1000;
        var h = total / 3600;
        var m = (total % 3600) / 60;
        var s = total % 60;
        if (h > 0) {
            return h.toString() + ":" + m.format("%02d") + ":" + s.format("%02d");
        }
        return m.toString() + ":" + s.format("%02d");
    }

    //! m/s を km/h の整数にする
    function kmh(speed as Float?) as String {
        return speed == null ? EMPTY : (speed * 3.6).format("%.0f");
    }

    function km(meters as Float?) as String {
        return meters == null ? EMPTY : (meters / 1000.0).format("%.1f") + " km";
    }
}
