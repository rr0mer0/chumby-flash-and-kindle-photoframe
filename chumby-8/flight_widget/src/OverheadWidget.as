class OverheadWidget {
    private static var STAGE_W:Number = 800;
    private static var STAGE_H:Number = 600;
    private static var NUM_ROWS:Number = 8;
    private static var POLL_MS:Number = 4000;
    private static var REQ_TIMEOUT_MS:Number = 6000;

    private var rootMc:MovieClip;
    private var bgMc:MovieClip;
    private var rowsMc:MovieClip;
    private var statusDotMc:MovieClip;
    private var hitLeftMc:MovieClip;
    private var hitRightMc:MovieClip;

    private var tfTitle:TextField;
    private var tfClock:TextField;
    private var tfEmpty:TextField;
    private var rowFields:Array;

    private var dataUrl:String;
    private var flights:Array;
    private var pageOffset:Number;
    private var hasConnected:Boolean;
    private var lastOkMs:Number;
    private var isLoading:Boolean;
    private var loadStartMs:Number;
    private var pollId:Number;
    private var xmlLoader:XML;
    private var destroyed:Boolean;

    public static function main(mc:MovieClip):Void {
        var app:OverheadWidget = new OverheadWidget(mc);
        mc._overheadWidgetApp = app;
    }

    public function OverheadWidget(mc:MovieClip) {
        this.rootMc = mc;
        this.flights = [];
        this.rowFields = [];
        this.pageOffset = 0;
        this.hasConnected = false;
        this.lastOkMs = 0;
        this.isLoading = false;
        this.loadStartMs = 0;
        this.destroyed = false;

        if (_root.dataUrl != undefined && String(_root.dataUrl).length > 0) {
            this.dataUrl = String(_root.dataUrl);
        } else {
            this.dataUrl = "http://127.0.0.1:8080/flight.xml";
        }

        Stage.scaleMode = "noScale";
        Stage.align = "TL";

        buildLayers();
        render();

        var self:OverheadWidget = this;
        this.xmlLoader = new XML();
        this.xmlLoader.ignoreWhite = true;
        this.xmlLoader.onLoad = function(success:Boolean):Void {
            self.onXmlLoaded(success, self.xmlLoader);
        };
        this.rootMc.onUnload = function():Void {
            self.destroy();
        };

        pollFlights();
        this.pollId = setInterval(this, "pollFlights", POLL_MS);
    }

    public function destroy():Void {
        if (destroyed) return;
        destroyed = true;
        if (pollId != undefined) { clearInterval(pollId); pollId = 0; }
        if (xmlLoader != null) { xmlLoader.onLoad = null; delete xmlLoader.onLoad; xmlLoader = null; }
        if (hitLeftMc != null) { hitLeftMc.onRelease = null; }
        if (hitRightMc != null) { hitRightMc.onRelease = null; }
        rootMc.onUnload = null;
        delete rootMc._overheadWidgetApp;
    }

    private function buildLayers():Void {
        bgMc = rootMc.createEmptyMovieClip("bgMc", 1);
        drawRect(bgMc, 0, 0, STAGE_W, STAGE_H, 0x12110F, 100);
        // Amber accent rule as filled rect (no lineStyle mixed with fills)
        drawRect(bgMc, 24, 78, STAGE_W - 48, 3, 0xE8B944, 100);

        rowsMc = rootMc.createEmptyMovieClip("rowsMc", 2);
        statusDotMc = rootMc.createEmptyMovieClip("statusDotMc", 3);

        tfTitle = makeText("tfTitle", 10, 24, 16, 300, 56, "ArialBold", 42, 0xE8B944, "left");
        tfTitle.text = "OVERHEAD";
        tfClock = makeText("tfClock", 11, 330, 30, 420, 38, "ArialReg", 24, 0xE4E0D6, "right");

        // Column headers
        makeText("hCs",   12, 32,  92, 148, 26, "ArialBold", 18, 0x918C82, "left").text = "FLIGHT";
        makeText("hType", 13, 184, 92, 104, 26, "ArialBold", 18, 0x918C82, "left").text = "TYPE";
        makeText("hFrom", 14, 292, 92, 96,  26, "ArialBold", 18, 0x918C82, "left").text = "FROM";
        makeText("hTo",   15, 392, 92, 96,  26, "ArialBold", 18, 0x918C82, "left").text = "TO";
        makeText("hAlt",  16, 488, 92, 114, 26, "ArialBold", 18, 0x918C82, "right").text = "ALT FT";
        makeText("hSpd",  17, 608, 92, 86,  26, "ArialBold", 18, 0x918C82, "right").text = "MPH";
        makeText("hMi",   18, 700, 92, 72,  26, "ArialBold", 18, 0x918C82, "right").text = "MI";

        tfEmpty = makeText("tfEmpty", 19, 24, 286, 752, 52, "ArialBold", 32, 0x918C82, "center");

        var i:Number;
        for (i = 0; i < NUM_ROWS; i++) {
            var y:Number = 124 + i * 57;
            var baseD:Number = 22 + i * 7;
            rowFields.push({
                cs:   makeText("rCs" + i,   baseD,     32,  y + 9, 148, 36, "ArialBold", 26, 0xE8B944, "left"),
                type: makeText("rType" + i, baseD + 1, 184, y + 10, 104, 34, "ArialReg",  24, 0xE4E0D6, "left"),
                orig: makeText("rOrig" + i, baseD + 2, 292, y + 10, 96,  34, "ArialBold", 24, 0xE4E0D6, "left"),
                dest: makeText("rDest" + i, baseD + 3, 392, y + 10, 96,  34, "ArialBold", 24, 0xE4E0D6, "left"),
                alt:  makeText("rAlt" + i,  baseD + 4, 488, y + 10, 114, 34, "ArialReg",  24, 0xE4E0D6, "right"),
                spd:  makeText("rSpd" + i,  baseD + 5, 608, y + 10, 86,  34, "ArialReg",  24, 0xC8C2B6, "right"),
                mi:   makeText("rMi" + i,   baseD + 6, 700, y + 10, 72,  34, "ArialReg",  24, 0xE4E0D6, "right")
            });
        }

        hitLeftMc = makeHitZone("hitLeftMc", 90, 0, 44, 400, STAGE_H - 44);
        hitRightMc = makeHitZone("hitRightMc", 91, 400, 44, 400, STAGE_H - 44);
        var self:OverheadWidget = this;
        hitLeftMc.onRelease = function():Void { self.stepPage(-1); };
        hitRightMc.onRelease = function():Void { self.stepPage(1); };
    }

    private function makeText(name:String, depth:Number, x:Number, y:Number, w:Number, h:Number,
                              fontName:String, size:Number, color:Number, align:String):TextField {
        var tf:TextField = rootMc.createTextField(name, depth, x, y, w, h);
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

    private function makeHitZone(name:String, depth:Number, x:Number, y:Number, w:Number, h:Number):MovieClip {
        var mc:MovieClip = rootMc.createEmptyMovieClip(name, depth);
        mc._x = x;
        mc._y = y;
        drawRect(mc, 0, 0, w, h, 0x000000, 0);
        mc.useHandCursor = false;
        return mc;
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

    private function drawEllipse(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number, color:Number, alpha:Number):Void {
        var c:Number = 0.4142135624;
        var s:Number = 0.7071067812;
        mc.beginFill(color, alpha);
        mc.moveTo(cx + rx, cy);
        mc.curveTo(cx + rx, cy + c * ry, cx + s * rx, cy + s * ry);
        mc.curveTo(cx + c * rx, cy + ry, cx, cy + ry);
        mc.curveTo(cx - c * rx, cy + ry, cx - s * rx, cy + s * ry);
        mc.curveTo(cx - rx, cy + c * ry, cx - rx, cy);
        mc.curveTo(cx - rx, cy - c * ry, cx - s * rx, cy - s * ry);
        mc.curveTo(cx - c * rx, cy - ry, cx, cy - ry);
        mc.curveTo(cx + c * rx, cy - ry, cx + s * rx, cy - s * ry);
        mc.curveTo(cx + rx, cy - c * ry, cx + rx, cy);
        mc.endFill();
    }

    public function pollFlights():Void {
        if (destroyed || xmlLoader == null) return;
        var now:Number = (new Date()).getTime();
        if (isLoading && (now - loadStartMs < REQ_TIMEOUT_MS)) return;
        isLoading = true;
        loadStartMs = now;

        var sep:String = (dataUrl.indexOf("?") >= 0) ? "&" : "?";
        xmlLoader.load(dataUrl + sep + "t=" + now);
    }

    private function onXmlLoaded(success:Boolean, xml:XML):Void {
        if (destroyed) return;
        isLoading = false;
        if (success && xml.firstChild != null && xml.firstChild.nodeName == "flights") {
            hasConnected = true;
            lastOkMs = (new Date()).getTime();

            var parsed:Array = [];
            var nodes:Array = xml.firstChild.childNodes;
            var i:Number;
            for (i = 0; i < nodes.length; i++) {
                var n:XMLNode = nodes[i];
                if (n.nodeName != "flight") continue;
                var a:Object = n.attributes;
                var spdRaw:String = (a.spd != undefined) ? String(a.spd) : "-";
                var spdParts:Array = spdRaw.split(" ");
                parsed.push({
                    cs: (a.cs != undefined) ? String(a.cs) : "---",
                    type: (a.type != undefined) ? String(a.type) : "-",
                    orig: (a.orig != undefined) ? String(a.orig) : "-",
                    dest: (a.dest != undefined) ? String(a.dest) : "-",
                    altnum: (a.altnum != undefined) ? String(a.altnum) : "-",
                    spdnum: (spdParts.length > 0 && spdParts[0].length > 0) ? spdParts[0] : "-",
                    distmi: (a.distmi != undefined) ? String(a.distmi) : "-"
                });
            }
            flights = parsed;
            if (pageOffset >= flights.length) pageOffset = 0;
        }
        render();
    }

    public function stepPage(delta:Number):Void {
        if (flights.length <= 1) return;
        pageOffset = (pageOffset + delta) % flights.length;
        if (pageOffset < 0) pageOffset += flights.length;
        render();
    }

    private function formatClock24():String {
        var d:Date = new Date();
        var h:Number = d.getHours();
        var m:Number = d.getMinutes();
        return ((h < 10) ? ("0" + h) : String(h)) + ":" + ((m < 10) ? ("0" + m) : String(m));
    }

    private function render():Void {
        var now:Number = (new Date()).getTime();
        var isLive:Boolean = hasConnected && ((now - lastOkMs) < 12000);
        statusDotMc.clear();
        drawEllipse(statusDotMc, 768, 44, 7, 7, isLive ? 0x2DB86A : 0xD98A2B, 100);

        tfClock.text = "DENVER 80202 - " + formatClock24();
        rowsMc.clear();

        var i:Number;
        if (flights.length == 0) {
            tfEmpty._visible = true;
            tfEmpty.text = hasConnected ? "NO AIRCRAFT IN RANGE" : "CONNECTING TO 127.0.0.1:8080";
            for (i = 0; i < NUM_ROWS; i++) {
                var rEmpty:Object = rowFields[i];
                rEmpty.cs._visible = false;
                rEmpty.type._visible = false;
                rEmpty.orig._visible = false;
                rEmpty.dest._visible = false;
                rEmpty.alt._visible = false;
                rEmpty.spd._visible = false;
                rEmpty.mi._visible = false;
            }
            return;
        }

        tfEmpty._visible = false;
        var count:Number = (flights.length < NUM_ROWS) ? flights.length : NUM_ROWS;
        for (i = 0; i < NUM_ROWS; i++) {
            var rf:Object = rowFields[i];
            if (i >= count) {
                rf.cs._visible = false;
                rf.type._visible = false;
                rf.orig._visible = false;
                rf.dest._visible = false;
                rf.alt._visible = false;
                rf.spd._visible = false;
                rf.mi._visible = false;
                continue;
            }
            var idx:Number = (pageOffset + i) % flights.length;
            var ac:Object = flights[idx];
            var y:Number = 124 + i * 57;
            drawRect(rowsMc, 20, y, STAGE_W - 40, 49, (i == 0) ? 0x2A261E : 0x1C1A17, 100);

            var orig:String = (ac.orig != "..." && ac.orig != "AIR" && ac.orig.length <= 4) ? ac.orig.substr(0, 3) : "-";
            var dest:String = (ac.dest != "..." && ac.dest != "AIR" && ac.dest != "LCL" && ac.dest.length <= 4) ? ac.dest.substr(0, 3) : "-";

            rf.cs.text = ac.cs.substr(0, 8);
            rf.type.text = (ac.type.length > 0) ? ac.type.substr(0, 4) : "-";
            rf.orig.text = orig;
            rf.dest.text = dest;
            rf.alt.text = ac.altnum;
            rf.spd.text = ac.spdnum;
            rf.mi.text = ac.distmi;

            rf.cs._visible = true;
            rf.type._visible = true;
            rf.orig._visible = true;
            rf.dest._visible = true;
            rf.alt._visible = true;
            rf.spd._visible = true;
            rf.mi._visible = true;
        }
    }
}
