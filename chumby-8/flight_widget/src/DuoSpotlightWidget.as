class DuoSpotlightWidget {
    private static var STAGE_W:Number = 800;
    private static var STAGE_H:Number = 600;
    private static var POLL_MS:Number = 4000;
    private static var CLOCK_MS:Number = 1000;
    private static var REQ_TIMEOUT_MS:Number = 6000;

    private static var DIRS:Array = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];

    private var rootMc:MovieClip;
    private var bgFillMc:MovieClip;
    private var bgLineMc:MovieClip;
    private var silMc:MovieClip;
    private var hitLeftMc:MovieClip;
    private var hitRightMc:MovieClip;

    private var tfClockWeather:TextField;
    private var tfFooter:TextField;
    private var cards:Array;

    private var dataUrl:String;
    private var flights:Array;
    private var pageOffset:Number;
    private var wTemp:String;
    private var wCond:String;
    private var hasConnected:Boolean;
    private var lastOkMs:Number;
    private var isLoading:Boolean;
    private var loadStartMs:Number;
    private var pollId:Number;
    private var clockId:Number;
    private var xmlLoader:XML;
    private var destroyed:Boolean;

    public static function main(mc:MovieClip):Void {
        var app:DuoSpotlightWidget = new DuoSpotlightWidget(mc);
        mc._duoSpotlightApp = app;
    }

    public function DuoSpotlightWidget(mc:MovieClip) {
        this.rootMc = mc;
        this.flights = [];
        this.cards = [];
        this.pageOffset = 0;
        this.wTemp = "--";
        this.wCond = "Loading...";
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
        renderClock();
        render();

        var self:DuoSpotlightWidget = this;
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
        this.clockId = setInterval(this, "renderClock", CLOCK_MS);
    }

    public function destroy():Void {
        if (destroyed) return;
        destroyed = true;
        if (pollId != undefined) { clearInterval(pollId); pollId = 0; }
        if (clockId != undefined) { clearInterval(clockId); clockId = 0; }
        if (xmlLoader != null) { xmlLoader.onLoad = null; delete xmlLoader.onLoad; xmlLoader = null; }
        if (hitLeftMc != null) { hitLeftMc.onRelease = null; }
        if (hitRightMc != null) { hitRightMc.onRelease = null; }
        rootMc.onUnload = null;
        delete rootMc._duoSpotlightApp;
    }

    private function buildLayers():Void {
        bgFillMc = rootMc.createEmptyMovieClip("bgFillMc", 1);
        bgLineMc = rootMc.createEmptyMovieClip("bgLineMc", 2);
        silMc = rootMc.createEmptyMovieClip("silMc", 3);

        drawRect(bgFillMc, 0, 0, STAGE_W, STAGE_H, 0x0C0F15, 100);

        makeText("tfTitle", 10, 24, 12, 420, 28, "ArialBold", 17, 0xEBC850, "left").text = "OVERHEAD SPOTLIGHT  //  DENVER, CO";
        tfClockWeather = makeText("tfClockWeather", 11, 444, 12, 332, 28, "ArialBold", 16, 0xB4C8E1, "right");
        tfFooter = makeText("tfFooter", 12, 24, 570, 752, 22, "ArialReg", 13, 0x6E829B, "left");

        var idx:Number;
        for (idx = 0; idx < 2; idx++) {
            var x0:Number = 20 + idx * 386;
            var w:Number = 374;
            // Card fill & border (strictly separated clips)
            drawRect(bgFillMc, x0, 44, w, 518, 0x141922, 100);
            drawBoxOutline(bgLineMc, x0, 44, w, 518, 2, 0x2D3A4C);
            // Preview box (light studio backdrop so architectural liveried aircraft pop cleanly!)
            drawRect(bgFillMc, x0 + 16, 106, w - 32, 94, 0xEDF1F6, 100);
            drawBoxOutline(bgLineMc, x0 + 16, 106, w - 32, 94, 1, 0x3B4C62);
            // Horizontal rule under route
            drawRect(bgFillMc, x0 + 18, 324, w - 36, 1, 0x263040, 100);

            var dBase:Number = 20 + idx * 14;
            var cObj:Object = {
                badge:   makeText("cBadge" + idx, dBase,      x0 + 18, 56,  338, 24, "ArialBold", 16, 0x5FC3FF, "left"),
                airline: makeText("cAl" + idx,    dBase + 1,  x0 + 18, 78,  338, 22, "ArialReg",  15, 0xA5B9D2, "left"),
                cs:      makeText("cCs" + idx,    dBase + 2,  x0 + 18, 210, 338, 54, "ArialBold", 42, 0xFAFCFF, "left"),
                route:   makeText("cRt" + idx,    dBase + 3,  x0 + 18, 266, 338, 48, "ArialBold", 36, 0xFFCD41, "left"),
                k0:      makeText("cK0" + idx,    dBase + 4,  x0 + 18, 344, 128, 28, "ArialBold", 18, 0x87A0BE, "left"),
                v0:      makeText("cV0" + idx,    dBase + 5,  x0 + 148, 340, 210, 32, "ArialBold", 24, 0xF0F6FF, "left"),
                k1:      makeText("cK1" + idx,    dBase + 6,  x0 + 18, 396, 128, 28, "ArialBold", 18, 0x87A0BE, "left"),
                v1:      makeText("cV1" + idx,    dBase + 7,  x0 + 148, 392, 210, 32, "ArialBold", 24, 0xF0F6FF, "left"),
                k2:      makeText("cK2" + idx,    dBase + 8,  x0 + 18, 448, 128, 28, "ArialBold", 18, 0x87A0BE, "left"),
                v2:      makeText("cV2" + idx,    dBase + 9,  x0 + 148, 444, 210, 32, "ArialBold", 24, 0xF0F6FF, "left"),
                k3:      makeText("cK3" + idx,    dBase + 10, x0 + 18, 500, 128, 28, "ArialBold", 18, 0x87A0BE, "left"),
                v3:      makeText("cV3" + idx,    dBase + 11, x0 + 148, 496, 210, 32, "ArialBold", 24, 0xF0F6FF, "left"),
                empty:   makeText("cEmp" + idx,   dBase + 12, x0 + 18, 286, 338, 34, "ArialBold", 22, 0x6E829B, "center")
            };
            cObj.k0.text = "AIRCRAFT";
            cObj.k1.text = "ALTITUDE";
            cObj.k2.text = "SPEED";
            cObj.k3.text = "HEADING";
            cards.push(cObj);
        }

        hitLeftMc = makeHitZone("hitLeftMc", 80, 0, 44, 400, STAGE_H - 44);
        hitRightMc = makeHitZone("hitRightMc", 81, 400, 44, 400, STAGE_H - 44);
        var self:DuoSpotlightWidget = this;
        hitLeftMc.onRelease = function():Void { self.stepPage(-2); };
        hitRightMc.onRelease = function():Void { self.stepPage(2); };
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

    private function drawBoxOutline(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, thick:Number, color:Number):Void {
        mc.lineStyle(thick, color, 100);
        mc.moveTo(x, y);
        mc.lineTo(x + w, y);
        mc.lineTo(x + w, y + h);
        mc.lineTo(x, y + h);
        mc.lineTo(x, y);
    }

    private function drawPoly(mc:MovieClip, pts:Array, color:Number):Void {
        mc.beginFill(color, 100);
        mc.moveTo(pts[0][0], pts[0][1]);
        var i:Number;
        for (i = 1; i < pts.length; i++) mc.lineTo(pts[i][0], pts[i][1]);
        mc.lineTo(pts[0][0], pts[0][1]);
        mc.endFill();
    }

    private function drawCircleFill(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number, segs:Number, color:Number):Void {
        mc.beginFill(color, 100);
        mc.moveTo(cx + rx, cy);
        var i:Number;
        for (i = 1; i <= segs; i++) {
            var a:Number = (i / segs) * Math.PI * 2;
            mc.lineTo(cx + Math.cos(a) * rx, cy + Math.sin(a) * ry);
        }
        mc.endFill();
    }

    private function drawProfileSilhouette(idx:Number, cx:Number, cy:Number, ac:Object):Void {
        var holder:MovieClip = silMc.createEmptyMovieClip("s_" + idx, idx + 1);
        AircraftArt.draw(holder, cx, cy + 9, 0.50, ac);
    }

    public function renderClock():Void {
        var d:Date = new Date();
        var h:Number = d.getHours();
        var m:Number = d.getMinutes();
        var s:Number = d.getSeconds();
        var ampm:String = (h >= 12) ? "PM" : "AM";
        var h12:Number = h % 12;
        if (h12 == 0) h12 = 12;
        var mStr:String = (m < 10) ? ("0" + m) : String(m);
        var sStr:String = (s < 10) ? ("0" + s) : String(s);
        tfClockWeather.text = h12 + ":" + mStr + ":" + sStr + " " + ampm + "  |  " + wTemp + "F (" + wCond.substr(0, 12) + ")";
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
            var rootNode:XMLNode = xml.firstChild;
            hasConnected = true;
            lastOkMs = (new Date()).getTime();

            if (rootNode.attributes.temp != undefined) wTemp = String(rootNode.attributes.temp);
            if (rootNode.attributes.cond != undefined) wCond = String(rootNode.attributes.cond);

            var parsed:Array = [];
            var nodes:Array = rootNode.childNodes;
            var i:Number;
            for (i = 0; i < nodes.length; i++) {
                var n:XMLNode = nodes[i];
                if (n.nodeName != "flight") continue;
                var a:Object = n.attributes;
                parsed.push({
                    cs: (a.cs != undefined) ? String(a.cs) : "",
                    reg: (a.reg != undefined) ? String(a.reg) : "",
                    airline: (a.airline != undefined) ? String(a.airline) : "",
                    orig: (a.orig != undefined) ? String(a.orig) : "",
                    dest: (a.dest != undefined) ? String(a.dest) : "",
                    alt: (a.alt != undefined) ? String(a.alt) : "GND",
                    kt: (a.kt != undefined) ? Number(a.kt) : 0,
                    distnm: (a.distnm != undefined) ? String(a.distnm) : "0.0",
                    type: (a.type != undefined) ? String(a.type) : "UNK",
                    cat: (a.cat != undefined) ? String(a.cat) : "",
                    hdg: (a.hdg != undefined) ? Number(a.hdg) : 0,
                    heli: (a.heli != undefined) ? (String(a.heli) == "1") : false,
                    med: (a.med != undefined) ? (String(a.med) == "1") : false,
                    sqk: (a.sqk != undefined) ? String(a.sqk) : ""
                });
            }
            flights = parsed;
            if (pageOffset >= flights.length) pageOffset = 0;
        }
        renderClock();
        render();
    }

    public function stepPage(delta:Number):Void {
        if (flights.length <= 2) return;
        pageOffset = (pageOffset + delta) % flights.length;
        if (pageOffset < 0) pageOffset += flights.length;
        render();
    }

    private function setCardVisible(c:Object, vis:Boolean):Void {
        c.badge._visible = vis;
        c.airline._visible = vis;
        c.cs._visible = vis;
        c.route._visible = vis;
        c.k0._visible = vis; c.v0._visible = vis;
        c.k1._visible = vis; c.v1._visible = vis;
        c.k2._visible = vis; c.v2._visible = vis;
        c.k3._visible = vis; c.v3._visible = vis;
        c.empty._visible = !vis;
    }

    private function render():Void {
        silMc.removeMovieClip();
        silMc = rootMc.createEmptyMovieClip("silMc", 3);
        var now:Number = (new Date()).getTime();
        var isLive:Boolean = hasConnected && ((now - lastOkMs) < 12000);
        tfFooter.text = (isLive ? ("LIVE (" + flights.length + " AC)") : "CONNECTING...") +
            ((flights.length > 2) ? "   |   TAP LEFT / RIGHT TO PAGE FLIGHTS" : "   |   CLOSEST OVERHEAD AIRCRAFT");

        var idx:Number;
        for (idx = 0; idx < 2; idx++) {
            var c:Object = cards[idx];
            if (idx >= flights.length) {
                setCardVisible(c, false);
                c.empty.text = hasConnected ? "SCANNING SKY..." : "WAITING FOR DATA...";
                continue;
            }
            setCardVisible(c, true);
            var fIdx:Number = (pageOffset + idx) % flights.length;
            var ac:Object = flights[fIdx];
            var accent:Number = (ac.sqk.length > 0 || ac.med) ? 0xFF5555 : (ac.heli ? 0x50FF8C : 0x5FC3FF);

            var badge:String;
            if (ac.sqk == "7700") badge = "EMERGENCY 7700";
            else if (ac.sqk == "7600") badge = "RADIO LOSS 7600";
            else if (ac.sqk == "7500") badge = "HIJACK 7500";
            else if (ac.med) badge = "MEDEVAC";
            else if (ac.heli) badge = "HELICOPTER";
            else badge = "#" + (fIdx + 1) + " CLOSEST";

            c.badge.textColor = accent;
            c.badge.text = badge + "  |  " + ac.distnm + " NM AWAY";
            c.airline.text = (ac.airline.length > 0) ? ac.airline : ((ac.reg.length > 0) ? ac.reg : "PRIVATE / GA");

            var cx:Number = 20 + idx * 386 + 187;
            drawProfileSilhouette(idx, cx, 153, ac);

            c.cs.text = ac.cs;
            var routeStr:String = (ac.orig.length > 0 && ac.dest.length > 0 && ac.orig != "..." && ac.dest != "...") ? (ac.orig + " -> " + ac.dest) : "LOCAL FLIGHT";
            c.route.text = routeStr;

            var hdg3:String = (ac.hdg < 10) ? ("00" + ac.hdg) : ((ac.hdg < 100) ? ("0" + ac.hdg) : String(ac.hdg));
            var dirIdx:Number = Math.floor(((ac.hdg + 22.5) % 360) / 45);
            c.v0.text = (ac.type.length > 0) ? ac.type : "UNK";
            c.v1.text = ac.alt;
            c.v2.text = ac.kt + " kt";
            c.v3.text = hdg3 + " deg (" + DIRS[dirIdx] + ")";
        }
    }
}
