class OverheadWidget {
    private static var STAGE_W:Number = 320;
    private static var STAGE_H:Number = 240;
    private static var POLL_MS:Number = 2500;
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

        if (_root.dataUrl != undefined && String(_root.dataUrl).length > 0) {
            this.dataUrl = String(_root.dataUrl);
        } else {
            this.dataUrl = "http://127.0.0.1:8080/flight.xml";
        }

        Stage.scaleMode = "noScale";
        Stage.align = "TL";

        buildLayers();
        render();

        pollFlights();
        this.pollId = setInterval(this, "pollFlights", POLL_MS);
    }

    private function buildLayers():Void {
        bgMc = rootMc.createEmptyMovieClip("bgMc", 1);
        drawRect(bgMc, 0, 0, STAGE_W, STAGE_H, 0x12110F, 100);
        bgMc.lineStyle(1, 0xE8B944, 100);
        bgMc.moveTo(10, 32);
        bgMc.lineTo(STAGE_W - 10, 32);
        bgMc.lineStyle();

        rowsMc = rootMc.createEmptyMovieClip("rowsMc", 2);
        statusDotMc = rootMc.createEmptyMovieClip("statusDotMc", 3);

        tfTitle = makeText("tfTitle", 10, 10, 6, 130, 24, "ArialBold", 17, 0xE8B944, "left");
        tfTitle.text = "OVERHEAD";
        tfClock = makeText("tfClock", 11, 140, 11, 160, 18, "ArialReg", 10, 0xE4E0D6, "right");

        // Column headers
        makeText("hCs",   12, 12,  36, 70, 14, "ArialBold", 9, 0x918C82, "left").text = "FLIGHT";
        makeText("hType", 13, 84,  36, 46, 14, "ArialBold", 9, 0x918C82, "left").text = "TYPE";
        makeText("hFrom", 14, 132, 36, 46, 14, "ArialBold", 9, 0x918C82, "left").text = "FROM";
        makeText("hTo",   15, 178, 36, 46, 14, "ArialBold", 9, 0x918C82, "left").text = "TO";
        makeText("hAlt",  16, 214, 36, 54, 14, "ArialBold", 9, 0x918C82, "right").text = "ALT FT";
        makeText("hMi",   17, 270, 36, 40, 14, "ArialBold", 9, 0x918C82, "right").text = "MI";

        tfEmpty = makeText("tfEmpty", 18, 10, 116, 300, 24, "ArialBold", 13, 0x918C82, "center");

        var i:Number;
        for (i = 0; i < 6; i++) {
            var y:Number = 54 + i * 30;
            var baseD:Number = 20 + i * 6;
            rowFields.push({
                cs:   makeText("rCs" + i,   baseD,     12,  y + 5, 70, 18, "ArialBold", 12, 0xE8B944, "left"),
                type: makeText("rType" + i, baseD + 1, 84,  y + 6, 46, 17, "ArialReg",  11, 0xE4E0D6, "left"),
                orig: makeText("rOrig" + i, baseD + 2, 132, y + 6, 44, 17, "ArialBold", 11, 0xE4E0D6, "left"),
                dest: makeText("rDest" + i, baseD + 3, 178, y + 6, 44, 17, "ArialBold", 11, 0xE4E0D6, "left"),
                alt:  makeText("rAlt" + i,  baseD + 4, 214, y + 6, 54, 17, "ArialReg",  11, 0xE4E0D6, "right"),
                mi:   makeText("rMi" + i,   baseD + 5, 270, y + 6, 40, 17, "ArialReg",  11, 0xE4E0D6, "right")
            });
        }

        hitLeftMc = makeHitZone("hitLeftMc", 80, 0, 22, 160, STAGE_H - 22);
        hitRightMc = makeHitZone("hitRightMc", 81, 160, 22, 160, STAGE_H - 22);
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
        var now:Number = (new Date()).getTime();
        if (isLoading && (now - loadStartMs < REQ_TIMEOUT_MS)) return;
        isLoading = true;
        loadStartMs = now;

        var xml:XML = new XML();
        xml.ignoreWhite = true;
        var self:OverheadWidget = this;
        xml.onLoad = function(success:Boolean):Void {
            self.onXmlLoaded(success, xml);
        };
        var sep:String = (dataUrl.indexOf("?") >= 0) ? "&" : "?";
        xml.load(dataUrl + sep + "t=" + now);
    }

    private function onXmlLoaded(success:Boolean, xml:XML):Void {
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
                parsed.push({
                    cs: (a.cs != undefined) ? String(a.cs) : "---",
                    type: (a.type != undefined) ? String(a.type) : "-",
                    orig: (a.orig != undefined) ? String(a.orig) : "-",
                    dest: (a.dest != undefined) ? String(a.dest) : "-",
                    altnum: (a.altnum != undefined) ? String(a.altnum) : "-",
                    distmi: (a.distmi != undefined) ? String(a.distmi) : "-"
                });
            }
            flights = parsed;
            if (pageOffset >= flights.length) {
                pageOffset = 0;
            }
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
        drawEllipse(statusDotMc, 308, 17, 3, 3, isLive ? 0x2DB86A : 0xD98A2B, 100);

        tfClock.text = "DENVER 80202 - " + formatClock24();
        rowsMc.clear();

        var i:Number;
        if (flights.length == 0) {
            tfEmpty._visible = true;
            tfEmpty.text = hasConnected ? "NO AIRCRAFT IN RANGE" : "CONNECTING TO 127.0.0.1:8080";
            for (i = 0; i < 6; i++) {
                var rEmpty:Object = rowFields[i];
                rEmpty.cs._visible = false;
                rEmpty.type._visible = false;
                rEmpty.orig._visible = false;
                rEmpty.dest._visible = false;
                rEmpty.alt._visible = false;
                rEmpty.mi._visible = false;
            }
            return;
        }

        tfEmpty._visible = false;
        var count:Number = (flights.length < 6) ? flights.length : 6;
        for (i = 0; i < 6; i++) {
            var rf:Object = rowFields[i];
            if (i >= count) {
                rf.cs._visible = false;
                rf.type._visible = false;
                rf.orig._visible = false;
                rf.dest._visible = false;
                rf.alt._visible = false;
                rf.mi._visible = false;
                continue;
            }
            var idx:Number = (pageOffset + i) % flights.length;
            var ac:Object = flights[idx];
            var y:Number = 54 + i * 30;
            drawRect(rowsMc, 8, y, STAGE_W - 16, 26, (i == 0) ? 0x2A261E : 0x1C1A17, 100);

            var orig:String = (ac.orig != "..." && ac.orig != "AIR" && ac.orig.length <= 4) ? ac.orig.substr(0, 3) : "-";
            var dest:String = (ac.dest != "..." && ac.dest != "AIR" && ac.dest != "LCL" && ac.dest.length <= 4) ? ac.dest.substr(0, 3) : "-";

            rf.cs.text = ac.cs.substr(0, 7);
            rf.type.text = (ac.type.length > 0) ? ac.type.substr(0, 4) : "-";
            rf.orig.text = orig;
            rf.dest.text = dest;
            rf.alt.text = ac.altnum;
            rf.mi.text = ac.distmi;

            rf.cs._visible = true;
            rf.type._visible = true;
            rf.orig._visible = true;
            rf.dest._visible = true;
            rf.alt._visible = true;
            rf.mi._visible = true;
        }
    }
}
