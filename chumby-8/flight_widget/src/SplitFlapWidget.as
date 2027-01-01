class SplitFlapWidget {
    private static var STAGE_W:Number = 800;
    private static var STAGE_H:Number = 600;
    private static var POLL_MS:Number = 2500;
    private static var CLOCK_MS:Number = 1000;
    private static var REQ_TIMEOUT_MS:Number = 6000;

    private static var DAYS:Array = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    private static var MONTHS:Array = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    private static var DIRS:Array = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];

    private var rootMc:MovieClip;
    private var bgMc:MovieClip;
    private var tilesFillMc:MovieClip;
    private var planeMc:MovieClip;
    private var compassFillMc:MovieClip;
    private var compassLineMc:MovieClip;
    private var hitLeftMc:MovieClip;
    private var hitRightMc:MovieClip;

    private var tfClock:TextField;
    private var tfDate:TextField;
    private var tfWeather:TextField;
    private var tfHiLo:TextField;
    private var tfOrigCity:TextField;
    private var tfDestCity:TextField;
    private var tfMeta:TextField;
    private var tfAway:TextField;
    private var tfCompassLbl:TextField;
    private var tfRank:TextField;
    private var tfStandby:TextField;

    private var bigOrigChars:Array;
    private var bigDestChars:Array;
    private var csChars:Array;
    private var botChars:Array;

    private var dataUrl:String;
    private var flights:Array;
    private var selectedIdx:Number;
    private var selectedCs:String;
    private var wTemp:String;
    private var wCond:String;
    private var wHiLo:String;
    private var hasConnected:Boolean;
    private var lastOkMs:Number;
    private var isLoading:Boolean;
    private var loadStartMs:Number;
    private var pollId:Number;
    private var clockId:Number;

    public static function main(mc:MovieClip):Void {
        var app:SplitFlapWidget = new SplitFlapWidget(mc);
        mc._splitFlapApp = app;
    }

    public function SplitFlapWidget(mc:MovieClip) {
        this.rootMc = mc;
        this.flights = [];
        this.bigOrigChars = [];
        this.bigDestChars = [];
        this.csChars = [];
        this.botChars = [];
        this.selectedIdx = 0;
        this.selectedCs = "";
        this.wTemp = "--";
        this.wCond = "Loading...";
        this.wHiLo = "H:-- L:--";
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
        renderClock();
        render();

        pollFlights();
        this.pollId = setInterval(this, "pollFlights", POLL_MS);
        this.clockId = setInterval(this, "renderClock", CLOCK_MS);
    }

    private function buildLayers():Void {
        bgMc = rootMc.createEmptyMovieClip("bgMc", 1);
        drawRect(bgMc, 0, 0, STAGE_W, STAGE_H, 0xFFFFFF, 100);
        // Subtle rule under top-right weather block
        drawRect(bgMc, 540, 144, 232, 2, 0xD7DCE4, 100);

        tilesFillMc = rootMc.createEmptyMovieClip("tilesFillMc", 2);
        planeMc = rootMc.createEmptyMovieClip("planeMc", 3);
        compassFillMc = rootMc.createEmptyMovieClip("compassFillMc", 5);
        compassLineMc = rootMc.createEmptyMovieClip("compassLineMc", 6);

        makeText("tfSubHdr", 10, 32, 18, 360, 26, "ArialReg", 16, 0x5F6670, "left").text = "The sky over Denver, CO";

        // Top-right clock, date, and weather
        tfClock = makeText("tfClock", 11, 540, 14, 234, 48, "ArialBold", 36, 0x1A1E24, "right");
        tfDate = makeText("tfDate", 12, 540, 62, 234, 26, "ArialBold", 17, 0x414852, "right");
        tfWeather = makeText("tfWeather", 13, 540, 88, 234, 28, "ArialBold", 19, 0x1955AF, "right");
        tfHiLo = makeText("tfHiLo", 14, 540, 116, 234, 24, "ArialReg", 16, 0x555C66, "right");

        // Big 3-letter Origin & Destination split-flap tile text fields
        var i:Number;
        for (i = 0; i < 3; i++) {
            bigOrigChars.push(makeText("bo" + i, 20 + i, 32 + i * 64, 62, 58, 76, "ArialBold", 56, 0xF8F9FC, "center"));
            bigDestChars.push(makeText("bd" + i, 24 + i, 292 + i * 64, 62, 58, 76, "ArialBold", 56, 0xF8F9FC, "center"));
        }

        tfOrigCity = makeText("tfOrigCity", 28, 32, 148, 200, 26, "ArialBold", 17, 0x1C2026, "left");
        tfDestCity = makeText("tfDestCity", 29, 292, 148, 220, 26, "ArialBold", 17, 0x1C2026, "left");

        // Mini callsign tiles (up to 7)
        for (i = 0; i < 7; i++) {
            csChars.push(makeText("cs" + i, 30 + i, 32 + i * 28, 184, 24, 30, "ArialBold", 20, 0xF8F9FC, "center"));
        }
        tfMeta = makeText("tfMeta", 39, 240, 188, 530, 28, "ArialReg", 18, 0x2D323A, "left");

        // Bottom telemetry mini split-flap tiles (up to 21 chars across ALT / SPD / DIST)
        for (i = 0; i < 21; i++) {
            var tfb:TextField = makeText("bt" + i, 40 + i, 0, 514, 24, 30, "ArialBold", 19, 0xF8F9FC, "center");
            tfb._visible = false;
            botChars.push(tfb);
        }

        tfAway = makeText("tfAway", 65, 0, 520, 70, 26, "ArialReg", 17, 0x5F6670, "left");
        tfCompassLbl = makeText("tfCompassLbl", 66, 650, 516, 62, 28, "ArialBold", 20, 0x1C2026, "right");
        tfRank = makeText("tfRank", 67, 650, 558, 124, 26, "ArialBold", 17, 0x414852, "right");

        tfStandby = makeText("tfStandby", 68, 32, 270, 736, 44, "ArialBold", 26, 0x3C424B, "center");

        hitLeftMc = makeHitZone("hitLeftMc", 80, 0, 44, 400, STAGE_H - 44);
        hitRightMc = makeHitZone("hitRightMc", 81, 400, 44, 400, STAGE_H - 44);
        var self:SplitFlapWidget = this;
        hitLeftMc.onRelease = function():Void { self.stepFlight(-1); };
        hitRightMc.onRelease = function():Void { self.stepFlight(1); };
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

    private function drawCircleStroke(mc:MovieClip, cx:Number, cy:Number, r:Number, segs:Number, thick:Number, color:Number):Void {
        mc.lineStyle(thick, color, 100);
        mc.moveTo(cx + r, cy);
        var i:Number;
        for (i = 1; i <= segs; i++) {
            var a:Number = (i / segs) * Math.PI * 2;
            mc.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r);
        }
    }

    private function drawFlapTile(x:Number, y:Number, w:Number, h:Number):Void {
        drawRect(tilesFillMc, x, y, w, h, 0x222428, 100);
        drawRect(tilesFillMc, x, y + Math.floor(h / 2) - 1, w, 2, 0x0F1012, 100);
    }

    private function drawLiveryAircraft(ac:Object):Void {
        planeMc.removeMovieClip();
        planeMc = rootMc.createEmptyMovieClip("planeMc", 3);
        AircraftArt.draw(planeMc, 400, 368, 1.05, ac);
    }

    public function renderClock():Void {
        var d:Date = new Date();
        var h:Number = d.getHours();
        var m:Number = d.getMinutes();
        var ampm:String = (h >= 12) ? "PM" : "AM";
        var h12:Number = h % 12;
        if (h12 == 0) h12 = 12;
        var mStr:String = (m < 10) ? ("0" + m) : String(m);
        tfClock.text = h12 + ":" + mStr + " " + ampm;
        tfDate.text = DAYS[d.getDay()] + ", " + MONTHS[d.getMonth()] + " " + d.getDate() + ", " + d.getFullYear();
    }

    public function pollFlights():Void {
        var now:Number = (new Date()).getTime();
        if (isLoading && (now - loadStartMs < REQ_TIMEOUT_MS)) return;
        isLoading = true;
        loadStartMs = now;

        var xml:XML = new XML();
        xml.ignoreWhite = true;
        var self:SplitFlapWidget = this;
        xml.onLoad = function(success:Boolean):Void {
            self.onXmlLoaded(success, xml);
        };
        var sep:String = (dataUrl.indexOf("?") >= 0) ? "&" : "?";
        xml.load(dataUrl + sep + "t=" + now);
    }

    private function onXmlLoaded(success:Boolean, xml:XML):Void {
        isLoading = false;
        if (success && xml.firstChild != null && xml.firstChild.nodeName == "flights") {
            var rootNode:XMLNode = xml.firstChild;
            hasConnected = true;
            lastOkMs = (new Date()).getTime();

            if (rootNode.attributes.temp != undefined) wTemp = String(rootNode.attributes.temp);
            if (rootNode.attributes.cond != undefined) wCond = String(rootNode.attributes.cond);
            if (rootNode.attributes.hilo != undefined) wHiLo = String(rootNode.attributes.hilo);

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
                    orig: (a.orig != undefined) ? String(a.orig) : "FNL",
                    dest: (a.dest != undefined) ? String(a.dest) : "LCL",
                    ocity: (a.ocity != undefined) ? String(a.ocity) : "",
                    dcity: (a.dcity != undefined) ? String(a.dcity) : "",
                    altft: (a.altft != undefined) ? Number(a.altft) : 0,
                    spd: (a.spd != undefined) ? String(a.spd).toUpperCase().split(" ").join("") : "0MPH",
                    distmi: (a.distmi != undefined) ? String(a.distmi) : "0.0",
                    type: (a.type != undefined) ? String(a.type) : "",
                    cat: (a.cat != undefined) ? String(a.cat) : "",
                    hdg: (a.hdg != undefined) ? Number(a.hdg) : 0,
                    heli: (a.heli != undefined) ? (String(a.heli) == "1") : false,
                    med: (a.med != undefined) ? (String(a.med) == "1") : false
                });
            }
            flights = parsed;

            var matched:Number = -1;
            if (selectedCs.length > 0) {
                for (i = 0; i < flights.length; i++) {
                    if (flights[i].cs == selectedCs) { matched = i; break; }
                }
            }
            if (matched >= 0) selectedIdx = matched;
            else {
                selectedIdx = 0;
                selectedCs = (flights.length > 0) ? flights[0].cs : "";
            }
        }
        render();
    }

    public function stepFlight(delta:Number):Void {
        var maxCount:Number = (flights.length < 5) ? flights.length : 5;
        if (maxCount <= 1) return;
        selectedIdx = (selectedIdx + delta) % maxCount;
        if (selectedIdx < 0) selectedIdx += maxCount;
        selectedCs = flights[selectedIdx].cs;
        render();
    }

    private function render():Void {
        tfWeather.text = wTemp + "F | " + wCond.substr(0, 14);
        tfHiLo.text = wHiLo;

        tilesFillMc.clear();
        planeMc.removeMovieClip();
        planeMc = rootMc.createEmptyMovieClip("planeMc", 3);
        compassFillMc.clear();
        compassLineMc.clear();

        var i:Number;
        if (flights.length == 0) {
            for (i = 0; i < 3; i++) { bigOrigChars[i]._visible = false; bigDestChars[i]._visible = false; }
            for (i = 0; i < csChars.length; i++) csChars[i]._visible = false;
            for (i = 0; i < botChars.length; i++) botChars[i]._visible = false;
            tfOrigCity.text = "";
            tfDestCity.text = "";
            tfMeta.text = "";
            tfAway.text = "";
            tfCompassLbl.text = "";
            tfRank.text = "";
            tfStandby._visible = true;
            tfStandby.text = hasConnected ? "Scanning local airspace for overhead aircraft..." : "Connecting to 127.0.0.1:8080...";
            return;
        }

        tfStandby._visible = false;
        var maxCount:Number = (flights.length < 5) ? flights.length : 5;
        if (selectedIdx >= maxCount) selectedIdx = 0;
        var ac:Object = flights[selectedIdx];

        var orig:String = (ac.orig.length >= 3 && ac.orig != "..." && ac.orig != "AIR") ? ac.orig.substr(0, 3) : "FNL";
        var dest:String = (ac.dest.length >= 3 && ac.dest != "..." && ac.dest != "AIR") ? ac.dest.substr(0, 3) : "LCL";
        while (orig.length < 3) orig += " ";
        while (dest.length < 3) dest += " ";

        // Giant Origin -> Destination split-flap tiles
        for (i = 0; i < 3; i++) {
            drawFlapTile(32 + i * 64, 54, 58, 88);
            bigOrigChars[i].text = orig.charAt(i);
            bigOrigChars[i]._visible = true;

            drawFlapTile(292 + i * 64, 54, 58, 88);
            bigDestChars[i].text = dest.charAt(i);
            bigDestChars[i]._visible = true;
        }
        // Pure-fill route arrow between tiles
        drawRect(tilesFillMc, 232, 95, 34, 6, 0x191C20, 100);
        drawPoly(tilesFillMc, [[278, 98], [262, 87], [262, 109]], 0x191C20);

        tfOrigCity.text = (ac.ocity.length > 0) ? ac.ocity : "Denver";
        tfDestCity.text = (ac.dcity.length > 0) ? ac.dcity : "Local Flight";

        // Mini callsign tiles
        var csStr:String = ac.cs.substr(0, 7);
        for (i = 0; i < csChars.length; i++) {
            if (i < csStr.length) {
                drawFlapTile(32 + i * 28, 178, 24, 36);
                csChars[i].text = csStr.charAt(i);
                csChars[i]._visible = true;
            } else {
                csChars[i]._visible = false;
            }
        }
        var metaParts:Array = [];
        if (ac.airline.length > 0) metaParts.push(ac.airline);
        else metaParts.push(ac.med ? "MEDEVAC FLIGHT" : "GENERAL AVIATION");
        if (ac.type.length > 0) metaParts.push(ac.type);
        if (ac.reg.length > 0 && ac.reg != ac.cs) metaParts.push(ac.reg);
        tfMeta._x = 32 + csStr.length * 28 + 14;
        tfMeta.text = metaParts.join(", ");

        // Side-profile liveried aircraft
        drawLiveryAircraft(ac);

        // Bottom mini split-flap telemetry tiles: ALT + SPD + DIST
        var groups:Array = [
            String(Math.round(ac.altft)) + "FT",
            ac.spd,
            ac.distmi + "MI"
        ];
        var tx:Number = 32;
        var bi:Number = 0;
        var gIdx:Number;
        for (gIdx = 0; gIdx < groups.length; gIdx++) {
            var s:String = groups[gIdx];
            var ci:Number;
            for (ci = 0; ci < s.length && bi < botChars.length; ci++) {
                drawFlapTile(tx, 510, 24, 36);
                botChars[bi]._x = tx;
                botChars[bi].text = s.charAt(ci);
                botChars[bi]._visible = true;
                tx += 26;
                bi++;
            }
            tx += 16;
        }
        while (bi < botChars.length) {
            botChars[bi]._visible = false;
            bi++;
        }
        tfAway._x = tx - 8;
        tfAway.text = "away";

        // Compass dial & heading arrow
        var dirIdx:Number = Math.floor(((ac.hdg + 22.5) % 360) / 45);
        tfCompassLbl.text = DIRS[dirIdx];
        var ccx:Number = 744;
        var ccy:Number = 528;
        var ccr:Number = 22;
        drawCircleStroke(compassLineMc, ccx, ccy, ccr, 28, 2, 0x2D323A);
        var rad:Number = ac.hdg * Math.PI / 180.0;
        var ax:Number = ccx + Math.round(14 * Math.sin(rad));
        var ay:Number = ccy - Math.round(14 * Math.cos(rad));
        compassLineMc.lineStyle(3, 0x1C2026, 100);
        compassLineMc.moveTo(ccx, ccy);
        compassLineMc.lineTo(ax, ay);
        drawCircleFill(compassFillMc, ax, ay, 4, 4, 12, 0x1C2026);

        tfRank.text = "(#" + (selectedIdx + 1) + "/" + maxCount + ")";
    }
}
