class FlightWidget {
    private static var STAGE_W:Number = 320;
    private static var STAGE_H:Number = 240;
    private static var SKY_H:Number = 110;
    private static var POLL_MS:Number = 2500;
    private static var REQ_TIMEOUT_MS:Number = 6000;

    private var rootMc:MovieClip;
    private var bgMc:MovieClip;
    private var planeMc:MovieClip;
    private var arrowMc:MovieClip;
    private var statusDotMc:MovieClip;
    private var hitLeftMc:MovieClip;
    private var hitRightMc:MovieClip;

    private var tfCallsign:TextField;
    private var tfCounter:TextField;
    private var tfAirline:TextField;
    private var tfOrig:TextField;
    private var tfDest:TextField;
    private var tfOrigCity:TextField;
    private var tfDestCity:TextField;
    private var tfLine1:TextField;
    private var tfLine2:TextField;
    private var tfPrevHint:TextField;
    private var tfWeatherHint:TextField;
    private var tfNextHint:TextField;

    private var tfStandbyTitle:TextField;
    private var tfStandbyTime:TextField;
    private var tfStandbyTemp:TextField;
    private var tfStandbyCond:TextField;
    private var tfStandbyMeta:TextField;

    private var dataUrl:String;
    private var flights:Array;
    private var selectedIdx:Number;
    private var selectedCs:String;
    private var weatherTemp:String;
    private var weatherCond:String;
    private var weatherHilo:String;
    private var weatherWind:String;
    private var weatherHum:String;
    private var hasConnected:Boolean;
    private var lastOkMs:Number;
    private var isLoading:Boolean;
    private var loadStartMs:Number;
    private var pollId:Number;

    public static function main(mc:MovieClip):Void {
        var app:FlightWidget = new FlightWidget(mc);
        mc._flightWidgetApp = app;
    }

    public function FlightWidget(mc:MovieClip) {
        this.rootMc = mc;
        this.flights = [];
        this.selectedIdx = 0;
        this.selectedCs = "";
        this.weatherTemp = "--";
        this.weatherCond = "";
        this.weatherHilo = "";
        this.weatherWind = "";
        this.weatherHum = "";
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
        drawBackground();

        planeMc = rootMc.createEmptyMovieClip("planeMc", 2);
        arrowMc = rootMc.createEmptyMovieClip("arrowMc", 3);
        statusDotMc = rootMc.createEmptyMovieClip("statusDotMc", 4);

        // Flight card text fields
        tfCallsign = makeText("tfCallsign", 10, 8, 6, 210, 18, "ArialBold", 11, 0x2D4E73, "left");
        tfCounter = makeText("tfCounter", 11, 224, 6, 74, 18, "ArialBold", 11, 0x2D4E73, "right");
        tfAirline = makeText("tfAirline", 12, 10, 113, 300, 18, "ArialBold", 11, 0x4E5C6C, "center");

        tfOrig = makeText("tfOrig", 13, 14, 128, 130, 38, "ArialBold", 30, 0x10141A, "center");
        tfDest = makeText("tfDest", 14, 176, 128, 130, 38, "ArialBold", 30, 0x10141A, "center");

        tfOrigCity = makeText("tfOrigCity", 15, 8, 165, 142, 18, "ArialReg", 11, 0x374658, "center");
        tfDestCity = makeText("tfDestCity", 16, 170, 165, 142, 18, "ArialReg", 11, 0x374658, "center");

        tfLine1 = makeText("tfLine1", 17, 10, 185, 300, 19, "ArialBold", 12, 0x526274, "center");
        tfLine2 = makeText("tfLine2", 18, 10, 202, 300, 18, "ArialReg", 12, 0x697686, "center");

        tfPrevHint = makeText("tfPrevHint", 19, 8, 222, 62, 16, "ArialBold", 9, 0x8A98A8, "left");
        tfWeatherHint = makeText("tfWeatherHint", 20, 70, 222, 180, 16, "ArialReg", 9, 0x7A8898, "center");
        tfNextHint = makeText("tfNextHint", 21, 250, 222, 62, 16, "ArialBold", 9, 0x8A98A8, "right");

        // Standby / connecting text fields
        tfStandbyTitle = makeText("tfStandbyTitle", 22, 10, 118, 300, 18, "ArialBold", 11, 0x4E5C6C, "center");
        tfStandbyTime = makeText("tfStandbyTime", 23, 10, 136, 300, 34, "ArialBold", 26, 0x10141A, "center");
        tfStandbyTemp = makeText("tfStandbyTemp", 24, 10, 172, 300, 22, "ArialBold", 15, 0x2D4E73, "center");
        tfStandbyCond = makeText("tfStandbyCond", 25, 10, 195, 300, 18, "ArialReg", 12, 0x526274, "center");
        tfStandbyMeta = makeText("tfStandbyMeta", 26, 10, 214, 300, 18, "ArialReg", 10, 0x7A8898, "center");

        // Draw static route arrow
        drawRouteArrow(160, 148);

        // Touchscreen tap zones (left = prev flight, right = next flight)
        // Start below y=22 so top edge stays clean for Control Panel access
        hitLeftMc = makeHitZone("hitLeftMc", 40, 0, 22, 160, STAGE_H - 22);
        hitRightMc = makeHitZone("hitRightMc", 41, 160, 22, 160, STAGE_H - 22);

        var self:FlightWidget = this;
        hitLeftMc.onRelease = function():Void {
            self.stepFlight(-1);
        };
        hitRightMc.onRelease = function():Void {
            self.stepFlight(1);
        };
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
        mc.beginFill(0x000000, 0);
        mc.moveTo(0, 0);
        mc.lineTo(w, 0);
        mc.lineTo(w, h);
        mc.lineTo(0, h);
        mc.lineTo(0, 0);
        mc.endFill();
        mc.useHandCursor = false;
        return mc;
    }

    private function drawBackground():Void {
        bgMc.clear();

        // Off-white card lower half
        bgMc.beginFill(0xF2F4F8, 100);
        bgMc.moveTo(0, 0);
        bgMc.lineTo(STAGE_W, 0);
        bgMc.lineTo(STAGE_W, STAGE_H);
        bgMc.lineTo(0, STAGE_H);
        bgMc.lineTo(0, 0);
        bgMc.endFill();

        // Sky vertical gradient (0..SKY_H)
        var colors:Array = [0x9EC8EC, 0xE2EEF8];
        var alphas:Array = [100, 100];
        var ratios:Array = [0, 255];
        var matrix:Object = {matrixType:"box", x:0, y:0, w:STAGE_W, h:SKY_H, r:Math.PI / 2};
        bgMc.beginGradientFill("linear", colors, alphas, ratios, matrix);
        bgMc.moveTo(0, 0);
        bgMc.lineTo(STAGE_W, 0);
        bgMc.lineTo(STAGE_W, SKY_H);
        bgMc.lineTo(0, SKY_H);
        bgMc.lineTo(0, 0);
        bgMc.endFill();

        // Soft vector clouds
        drawEllipse(bgMc, 52, 34, 26, 10, 0xF6F9FD, 92);
        drawEllipse(bgMc, 72, 30, 22, 12, 0xF6F9FD, 92);
        drawEllipse(bgMc, 248, 44, 30, 11, 0xF6F9FD, 92);
        drawEllipse(bgMc, 270, 40, 22, 13, 0xF6F9FD, 92);

        // Subtle divider line between sky and card
        bgMc.lineStyle(1, 0xDCE3EC, 100);
        bgMc.moveTo(0, SKY_H);
        bgMc.lineTo(STAGE_W, SKY_H);
        bgMc.lineStyle();
    }

    private function drawRouteArrow(ax:Number, ay:Number):Void {
        arrowMc.clear();
        arrowMc.lineStyle(3, 0x10141A, 100);
        arrowMc.moveTo(ax - 14, ay);
        arrowMc.lineTo(ax + 11, ay);
        arrowMc.lineStyle();
        arrowMc.beginFill(0x10141A, 100);
        arrowMc.moveTo(ax + 16, ay);
        arrowMc.lineTo(ax + 7, ay - 6);
        arrowMc.lineTo(ax + 7, ay + 6);
        arrowMc.lineTo(ax + 16, ay);
        arrowMc.endFill();
    }

    private function drawStatusDot(isLive:Boolean):Void {
        statusDotMc.clear();
        var col:Number = isLive ? 0x2DB86A : 0xD98A2B;
        drawEllipse(statusDotMc, 306, 13, 4, 4, col, 100);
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

    private function drawPoly(mc:MovieClip, pts:Array, color:Number):Void {
        mc.beginFill(color, 100);
        mc.moveTo(pts[0][0], pts[0][1]);
        var i:Number;
        for (i = 1; i < pts.length; i++) {
            mc.lineTo(pts[i][0], pts[i][1]);
        }
        mc.lineTo(pts[0][0], pts[0][1]);
        mc.endFill();
    }

    private function drawRect(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, color:Number):Void {
        mc.beginFill(color, 100);
        mc.moveTo(x, y);
        mc.lineTo(x + w, y);
        mc.lineTo(x + w, y + h);
        mc.lineTo(x, y + h);
        mc.lineTo(x, y);
        mc.endFill();
    }

    private function getLivery(cs:String, airline:String, med:Boolean):Object {
        if (med) {
            return {body:0xF6F8FA, belly:0xC8242C, tail:0xC8242C, accent:0xEB464B, eng:0xAAB2BE};
        }
        var uCs:String = cs.toUpperCase();
        var uAl:String = airline.toUpperCase();
        if (uCs.indexOf("UAL") == 0 || uAl.indexOf("UNITED") >= 0) {
            return {body:0xF4F6FA, belly:0x244E8A, tail:0x183E7A, accent:0x4898E0, eng:0x244E8A};
        }
        if (uCs.indexOf("SWA") == 0 || uAl.indexOf("SOUTHWEST") >= 0) {
            return {body:0x2256A8, belly:0xD63438, tail:0x2256A8, accent:0xF4B82A, eng:0xD63438};
        }
        if (uCs.indexOf("DAL") == 0 || uAl.indexOf("DELTA") >= 0) {
            return {body:0xF4F6FA, belly:0x1C2C54, tail:0x1C2C54, accent:0xCC2638, eng:0x1C2C54};
        }
        if (uCs.indexOf("AAL") == 0 || uAl.indexOf("AMERICAN") >= 0) {
            return {body:0xDEE4EC, belly:0xAFB8C4, tail:0x1C56A8, accent:0xD42E36, eng:0xB9C2CE};
        }
        if (uCs.indexOf("FFT") == 0 || uAl.indexOf("FRONTIER") >= 0) {
            return {body:0xF4F6FA, belly:0xE8ECF2, tail:0x20844A, accent:0x76C044, eng:0x20844A};
        }
        if (uCs.indexOf("SKW") == 0 || uAl.indexOf("SKYWEST") >= 0) {
            return {body:0xF4F6FA, belly:0x204884, tail:0x183A72, accent:0x60A4E4, eng:0x204884};
        }
        return {body:0xF4F6FA, belly:0xD4DAE4, tail:0x2C5E9E, accent:0x70A2DA, eng:0x969EAA};
    }

    private function drawAircraft(ac:Object):Void {
        planeMc.removeMovieClip();
        planeMc = rootMc.createEmptyMovieClip("planeMc", 2);
        AircraftArt.draw(planeMc, 160, 72, 0.42, ac);
    }

    private function drawAirliner(cx:Number, cy:Number, liv:Object):Void {
        drawPoly(planeMc, [[cx - 72, cy - 26], [cx - 57, cy - 26], [cx - 44, cy - 4], [cx - 66, cy - 4]], liv.tail);
        drawPoly(planeMc, [[cx - 69, cy - 24], [cx - 63, cy - 24], [cx - 53, cy - 4], [cx - 62, cy - 4]], liv.accent);
        drawPoly(planeMc, [[cx - 68, cy - 5], [cx + 56, cy - 6], [cx + 76, cy - 1], [cx + 82, cy + 4], [cx + 76, cy + 7], [cx - 68, cy + 4]], liv.body);
        drawPoly(planeMc, [[cx - 66, cy + 3], [cx + 76, cy + 3], [cx + 72, cy + 8], [cx - 56, cy + 6]], liv.belly);
        drawPoly(planeMc, [[cx + 62, cy - 4], [cx + 72, cy - 1], [cx + 71, cy + 2], [cx + 62, cy + 1]], 0x243852);
        var wx:Number;
        for (wx = cx - 38; wx < cx + 52; wx += 6) {
            drawRect(planeMc, wx, cy - 2, 3, 3, 0x304866);
        }
        drawPoly(planeMc, [[cx - 6, cy + 3], [cx + 18, cy + 3], [cx - 2, cy + 23], [cx - 18, cy + 23]], 0xC4CCD8);
        drawEllipse(planeMc, cx + 7, cy + 13, 9, 4, liv.eng, 100);
    }

    public function pollFlights():Void {
        var now:Number = (new Date()).getTime();
        if (isLoading && (now - loadStartMs < REQ_TIMEOUT_MS)) {
            return;
        }
        isLoading = true;
        loadStartMs = now;

        var xml:XML = new XML();
        xml.ignoreWhite = true;
        var self:FlightWidget = this;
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

            if (rootNode.attributes.temp != undefined) {
                weatherTemp = String(rootNode.attributes.temp);
            }
            if (rootNode.attributes.cond != undefined) {
                weatherCond = String(rootNode.attributes.cond);
            }
            if (rootNode.attributes.hilo != undefined) {
                weatherHilo = String(rootNode.attributes.hilo);
            }
            if (rootNode.attributes.wind != undefined) {
                weatherWind = String(rootNode.attributes.wind);
            }
            if (rootNode.attributes.hum != undefined) {
                weatherHum = String(rootNode.attributes.hum);
            }

            var parsed:Array = [];
            var nodes:Array = rootNode.childNodes;
            var i:Number;
            for (i = 0; i < nodes.length; i++) {
                var n:XMLNode = nodes[i];
                if (n.nodeName != "flight") {
                    continue;
                }
                var a:Object = n.attributes;
                parsed.push({
                    cs: (a.cs != undefined) ? String(a.cs) : "",
                    airline: (a.airline != undefined) ? String(a.airline) : "UNKNOWN",
                    orig: (a.orig != undefined) ? String(a.orig) : "---",
                    dest: (a.dest != undefined) ? String(a.dest) : "---",
                    ocity: (a.ocity != undefined) ? String(a.ocity) : "",
                    dcity: (a.dcity != undefined) ? String(a.dcity) : "",
                    alt: (a.alt != undefined) ? String(a.alt) : "-- ft",
                    spd: (a.spd != undefined) ? String(a.spd) : "-- mph",
                    dist: (a.dist != undefined) ? String(a.dist) : "-- mi",
                    type: (a.type != undefined) ? String(a.type) : "",
                    cat: (a.cat != undefined) ? String(a.cat) : "",
                    heli: (a.heli != undefined) ? String(a.heli) : "0",
                    med: (a.med != undefined) ? String(a.med) : "0",
                    vrate: (a.vrate != undefined) ? Number(a.vrate) : 0
                });
            }
            flights = parsed;

            // Auto-track closest (#1) unless the user tapped to inspect another aircraft
            if (selectedCs.length > 0) {
                var matched:Number = -1;
                for (i = 0; i < flights.length; i++) {
                    if (flights[i].cs == selectedCs) {
                        matched = i;
                        break;
                    }
                }
                if (matched >= 0) {
                    selectedIdx = matched;
                } else {
                    selectedIdx = 0;
                    selectedCs = "";
                }
            } else {
                selectedIdx = 0;
            }
        }
        render();
    }

    public function stepFlight(delta:Number):Void {
        if (flights.length <= 1) {
            return;
        }
        selectedIdx = (selectedIdx + delta) % flights.length;
        if (selectedIdx < 0) {
            selectedIdx += flights.length;
        }
        selectedCs = (selectedIdx == 0) ? "" : flights[selectedIdx].cs;
        render();
    }

    private function formatClock():String {
        var d:Date = new Date();
        var h:Number = d.getHours();
        var m:Number = d.getMinutes();
        var ampm:String = (h >= 12) ? "PM" : "AM";
        var h12:Number = h % 12;
        if (h12 == 0) {
            h12 = 12;
        }
        var mStr:String = (m < 10) ? ("0" + m) : String(m);
        return h12 + ":" + mStr + " " + ampm;
    }

    private function setFlightVisible(vis:Boolean):Void {
        arrowMc._visible = vis;
        tfCallsign._visible = vis;
        tfCounter._visible = vis;
        tfAirline._visible = vis;
        tfOrig._visible = vis;
        tfDest._visible = vis;
        tfOrigCity._visible = vis;
        tfDestCity._visible = vis;
        tfLine1._visible = vis;
        tfLine2._visible = vis;
        tfPrevHint._visible = vis;
        tfWeatherHint._visible = vis;
        tfNextHint._visible = vis;

        tfStandbyTitle._visible = !vis;
        tfStandbyTime._visible = !vis;
        tfStandbyTemp._visible = !vis;
        tfStandbyCond._visible = !vis;
        tfStandbyMeta._visible = !vis;
    }

    private function render():Void {
        var now:Number = (new Date()).getTime();
        var isLive:Boolean = hasConnected && ((now - lastOkMs) < 12000);
        drawStatusDot(isLive);

        if (flights.length > 0) {
            if (selectedIdx >= flights.length) {
                selectedIdx = 0;
            }
            var ac:Object = flights[selectedIdx];
            setFlightVisible(true);
            drawAircraft(ac);

            var csHeader:String = ac.cs;
            if (ac.type.length > 0) {
                csHeader += "  " + ac.type;
            }
            tfCallsign.text = csHeader;
            tfCounter.text = (flights.length > 1) ? ("#" + (selectedIdx + 1) + "/" + flights.length) : "LIVE";
            tfAirline.text = ac.airline;
            tfOrig.text = ac.orig;
            tfDest.text = ac.dest;
            tfOrigCity.text = ac.ocity;
            tfDestCity.text = ac.dcity;

            tfLine1.text = ac.alt + "  -  " + ac.spd;
            var distLine:String = ac.dist + " away";
            if (ac.vrate > 350) {
                distLine += "  (CLB)";
            } else if (ac.vrate < -350) {
                distLine += "  (DES)";
            }
            tfLine2.text = distLine;

            if (flights.length > 1) {
                tfPrevHint.text = "< PREV";
                tfNextHint.text = "NEXT >";
            } else {
                tfPrevHint.text = "";
                tfNextHint.text = "";
            }
            if (weatherTemp != "--" && weatherTemp.length > 0) {
                tfWeatherHint.text = weatherTemp + "F  " + weatherCond;
            } else {
                tfWeatherHint.text = "";
            }
        } else {
            setFlightVisible(false);
            drawAircraft(null);
            tfCallsign._visible = true;
            tfCounter._visible = true;
            tfCallsign.text = "ADS-B TRACKER";
            tfCounter.text = isLive ? "CLEAR" : "WAIT";

            if (!hasConnected) {
                tfStandbyTitle.text = "CONNECTING TO DATA BRIDGE";
                tfStandbyTime.text = formatClock();
                tfStandbyTemp.text = "127.0.0.1:8080";
                tfStandbyCond.text = "Waiting for flight.xml...";
                tfStandbyMeta.text = "Check flight_bridge.py and httpd";
            } else {
                tfStandbyTitle.text = "NO FLIGHTS NEARBY";
                tfStandbyTime.text = formatClock();
                tfStandbyTemp.text = (weatherTemp != "--") ? (weatherTemp + " F") : "--";
                tfStandbyCond.text = weatherCond;
                var meta:String = weatherHilo;
                if (weatherWind.length > 0) {
                    meta += "   " + weatherWind;
                }
                tfStandbyMeta.text = meta;
            }
        }
    }
}
