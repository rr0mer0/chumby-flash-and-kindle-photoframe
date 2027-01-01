class RingClockWidget {
    private static var STAGE_W:Number = 320;
    private static var STAGE_H:Number = 240;
    private static var CX:Number = 160;
    private static var CY:Number = 120;
    private static var INNER_R:Number = 35;
    private static var RING_W:Number = 11;
    private static var RING_GAP:Number = 2.5;

    private static var DAYS:Array = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
    private static var MONTHS:Array = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];

    private var rootMc:MovieClip;
    private var bgMc:MovieClip;
    private var tracksMc:MovieClip;
    private var baseArcsMc:MovieClip;
    private var secArcMc:MovieClip;
    private var baseLabelsMc:MovieClip;
    private var secLabelMc:MovieClip;
    private var hitMc:MovieClip;

    private var tfDigital:TextField;
    private var tfSub:TextField;

    private var mode:Number; // 0=Digital 12h, 1=Clean 12h, 2=Digital 24h, 3=Clean 24h
    private var lastBaseKey:String;
    private var lastSec:Number;
    private var tickId:Number;

    public static function main(mc:MovieClip):Void {
        var app:RingClockWidget = new RingClockWidget(mc);
        mc._ringClockApp = app;
    }

    public function RingClockWidget(mc:MovieClip) {
        this.rootMc = mc;
        this.mode = 0;
        this.lastBaseKey = "";
        this.lastSec = -1;

        Stage.scaleMode = "noScale";
        Stage.align = "TL";

        bgMc = rootMc.createEmptyMovieClip("bgMc", 1);
        tracksMc = rootMc.createEmptyMovieClip("tracksMc", 2);
        baseArcsMc = rootMc.createEmptyMovieClip("baseArcsMc", 3);
        secArcMc = rootMc.createEmptyMovieClip("secArcMc", 4);
        baseLabelsMc = rootMc.createEmptyMovieClip("baseLabelsMc", 10);
        secLabelMc = rootMc.createEmptyMovieClip("secLabelMc", 11);

        drawRect(bgMc, 0, 0, STAGE_W, STAGE_H, 0x333333, 100);
        drawTracks();

        tfDigital = makeText(rootMc, "tfDigital", 20, CX - 36, CY - 16, 72, 24, "ArialBold", 18, 0xF0F0F0, "center");
        tfSub = makeText(rootMc, "tfSub", 21, CX - 24, CY + 6, 48, 15, "ArialBold", 9, 0xB0B0B0, "center");

        hitMc = rootMc.createEmptyMovieClip("hitMc", 40);
        hitMc._x = 0;
        hitMc._y = 22;
        drawRect(hitMc, 0, 0, STAGE_W, STAGE_H - 22, 0x000000, 0);
        hitMc.useHandCursor = false;
        var self:RingClockWidget = this;
        hitMc.onRelease = function():Void {
            self.cycleMode();
        };

        render(true);
        tickId = setInterval(this, "onTick", 250);
    }

    public function cycleMode():Void {
        mode = (mode + 1) % 4;
        render(true);
    }

    public function onTick():Void {
        render(false);
    }

    private function drawRect(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, color:Number, alpha:Number):Void {
        mc.beginFill(color, alpha);
        mc.moveTo(x, y);
        mc.lineTo(x + w, y);
        mc.lineTo(x + w, y + h);
        mc.lineTo(x, y + h);
        mc.lineTo(x, y);
        mc.endFill();
    }

    private function makeText(parent:MovieClip, name:String, depth:Number, x:Number, y:Number, w:Number, h:Number,
                              fontName:String, size:Number, color:Number, align:String):TextField {
        var tf:TextField = parent.createTextField(name, depth, x, y, w, h);
        tf.embedFonts = true;
        tf.selectable = false;
        tf.multiline = false;
        tf.wordWrap = false;
        var fmt:TextFormat = new TextFormat();
        fmt.font = fontName;
        fmt.size = size;
        fmt.color = color;
        fmt.align = align;
        fmt.bold = (fontName == "ArialBold");
        tf.setNewTextFormat(fmt);
        tf.text = "";
        return tf;
    }

    private function drawTracks():Void {
        var i:Number;
        for (i = 0; i < 6; i++) {
            var midR:Number = INNER_R + i * (RING_W + RING_GAP) + RING_W / 2;
            tracksMc.lineStyle(RING_W, 0x3C3C3C, 100, false, "normal", "none");
            tracksMc.moveTo(CX + midR, CY);
            var s:Number;
            for (s = 1; s <= 60; s++) {
                var ang:Number = (s / 60) * Math.PI * 2;
                tracksMc.lineTo(CX + Math.cos(ang) * midR, CY + Math.sin(ang) * midR);
            }
        }
    }

    private function hlsColor(hueDeg:Number):Number {
        var h:Number = ((hueDeg % 360) + 360) % 360;
        // L = 0.60, S = 1.0 -> c = 0.80, m = 0.20
        var c:Number = 0.80;
        var m:Number = 0.20;
        var hp:Number = h / 60.0;
        var x:Number = c * (1 - Math.abs((hp % 2) - 1));
        var r1:Number = 0;
        var g1:Number = 0;
        var b1:Number = 0;
        if (hp < 1)      { r1 = c; g1 = x; b1 = 0; }
        else if (hp < 2) { r1 = x; g1 = c; b1 = 0; }
        else if (hp < 3) { r1 = 0; g1 = c; b1 = x; }
        else if (hp < 4) { r1 = 0; g1 = x; b1 = c; }
        else if (hp < 5) { r1 = x; g1 = 0; b1 = c; }
        else             { r1 = c; g1 = 0; b1 = x; }
        var r:Number = Math.round((r1 + m) * 255);
        var g:Number = Math.round((g1 + m) * 255);
        var b:Number = Math.round((b1 + m) * 255);
        return (r << 16) | (g << 8) | b;
    }

    private function drawArc(mc:MovieClip, midR:Number, sweepDeg:Number, color:Number):Void {
        var sweep:Number = sweepDeg;
        if (sweep < 2) sweep = 2;
        if (sweep > 358) sweep = 358;
        var steps:Number = Math.ceil(sweep / 5);
        if (steps < 2) steps = 2;

        mc.lineStyle(RING_W, color, 100, false, "normal", "round");
        var i:Number;
        for (i = 0; i <= steps; i++) {
            var deg:Number = (i / steps) * sweep;
            var rad:Number = (deg - 90) * Math.PI / 180;
            var px:Number = CX + Math.cos(rad) * midR;
            var py:Number = CY + Math.sin(rad) * midR;
            if (i == 0) mc.moveTo(px, py);
            else mc.lineTo(px, py);
        }
    }

    private function measureTextDeg(text:String, midR:Number):Number {
        var charW:Number = 5.4;
        var totalW:Number = text.length * charW + 8;
        var circum:Number = 2 * Math.PI * midR;
        return (totalW / circum) * 360;
    }

    private function drawCurvedLabel(container:MovieClip, prefix:String, depthBase:Number, midR:Number, endDeg:Number, text:String):Void {
        var charW:Number = 5.2;
        var totalW:Number = text.length * charW;
        var circum:Number = 2 * Math.PI * midR;
        var pad:Number = 4.5;
        var startDist:Number = (endDeg / 360) * circum - totalW - pad;

        var i:Number;
        for (i = 0; i < text.length; i++) {
            var ch:String = text.charAt(i);
            if (ch == " ") continue;
            var cDist:Number = startDist + (i + 0.5) * charW;
            var angRad:Number = -Math.PI / 2 + (cDist / circum) * Math.PI * 2;
            var deg:Number = (angRad + Math.PI / 2) * 180 / Math.PI;

            var holder:MovieClip = container.createEmptyMovieClip(prefix + "_" + i, depthBase + i);
            holder._x = CX + Math.cos(angRad) * midR;
            holder._y = CY + Math.sin(angRad) * midR;
            holder._rotation = deg;

            var tf:TextField = makeText(holder, "t", 1, -6, -7, 12, 14, "ArialBold", 8, 0x222222, "center");
            tf.text = ch;
        }
    }

    private function daySuffix(d:Number):String {
        if (d >= 11 && d <= 13) return "th";
        var r:Number = d % 10;
        if (r == 1) return "st";
        if (r == 2) return "nd";
        if (r == 3) return "rd";
        return "th";
    }

    private function pad2(n:Number):String {
        return (n < 10) ? ("0" + n) : String(n);
    }

    private function render(force:Boolean):Void {
        var now:Date = new Date();
        var dow:Number = now.getDay();
        var mon:Number = now.getMonth();
        var mday:Number = now.getDate();
        var h24:Number = now.getHours();
        var minute:Number = now.getMinutes();
        var sec:Number = now.getSeconds();

        var showDigital:Boolean = (mode == 0 || mode == 2);
        var use24h:Boolean = (mode == 2 || mode == 3);
        var h12:Number = h24 % 12;
        if (h12 == 0) h12 = 12;
        var ap:String = (h24 < 12) ? "am" : "pm";

        var baseKey:String = mon + "|" + mday + "|" + h24 + "|" + minute + "|" + mode;
        if (force || baseKey != lastBaseKey) {
            lastBaseKey = baseKey;
            baseArcsMc.clear();
            baseLabelsMc.removeMovieClip();
            baseLabelsMc = rootMc.createEmptyMovieClip("baseLabelsMc", 10);

            var hrDeg:Number = use24h ? ((h24 / 24.0) * 360.0) : ((h12 / 12.0) * 360.0);
            var hrLbl:String = use24h ? (pad2(h24) + " hr") : (pad2(h12) + " " + ap);
            var specs:Array = [
                {theta: ((dow + 1) / 7.0) * 360.0,  lbl: DAYS[dow]},
                {theta: ((mon + 1) / 12.0) * 360.0, lbl: MONTHS[mon]},
                {theta: (mday / 31.0) * 360.0,      lbl: mday + " " + daySuffix(mday)},
                {theta: hrDeg,                      lbl: hrLbl},
                {theta: (minute / 60.0) * 360.0,    lbl: pad2(minute) + ((minute == 1) ? " minute" : " minutes")}
            ];

            var i:Number;
            for (i = 0; i < specs.length; i++) {
                var midR:Number = INNER_R + i * (RING_W + RING_GAP) + RING_W / 2;
                var theta:Number = specs[i].theta;
                var lbl:String = specs[i].lbl;
                var minDeg:Number = measureTextDeg(lbl, midR);
                var drawDeg:Number = (theta > minDeg) ? theta : minDeg;
                drawArc(baseArcsMc, midR, drawDeg, hlsColor(theta));
                drawCurvedLabel(baseLabelsMc, "r" + i, i * 24, midR, drawDeg, lbl);
            }

            tfDigital._visible = showDigital;
            tfSub._visible = showDigital;
            if (showDigital) {
                tfDigital.text = use24h ? (pad2(h24) + ":" + pad2(minute)) : (h12 + ":" + pad2(minute));
                tfSub.text = use24h ? "24H" : ap.toUpperCase();
            }
        }

        if (force || sec != lastSec) {
            lastSec = sec;
            secArcMc.clear();
            secLabelMc.removeMovieClip();
            secLabelMc = rootMc.createEmptyMovieClip("secLabelMc", 11);

            var secMidR:Number = INNER_R + 5 * (RING_W + RING_GAP) + RING_W / 2;
            var secDeg:Number = (sec / 60.0) * 360.0;
            var secLbl:String = pad2(sec) + ((sec == 1) ? " second" : " seconds");
            var secMinDeg:Number = measureTextDeg(secLbl, secMidR);
            var secDrawDeg:Number = (secDeg > secMinDeg) ? secDeg : secMinDeg;
            drawArc(secArcMc, secMidR, secDrawDeg, hlsColor(secDeg));
            drawCurvedLabel(secLabelMc, "rs", 1, secMidR, secDrawDeg, secLbl);
        }
    }
}
