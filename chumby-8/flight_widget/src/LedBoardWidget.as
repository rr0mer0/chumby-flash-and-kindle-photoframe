class LedBoardWidget {
    private static var STAGE_W:Number = 800;
    private static var STAGE_H:Number = 600;
    private static var POLL_MS:Number = 4000;
    private static var REQ_TIMEOUT_MS:Number = 6000;

    private var rootMc:MovieClip;
    private var bgMc:MovieClip;
    private var logoMc:MovieClip;
    private var logoLineMc:MovieClip;
    private var arrowMc:MovieClip;
    private var dotsMc:MovieClip;
    private var statusDotMc:MovieClip;
    private var hitLeftMc:MovieClip;
    private var hitRightMc:MovieClip;

    private var tfBrand:TextField;
    private var tfBrandSub:TextField;
    private var tfFlt:TextField;
    private var tfLogoText:TextField;
    private var tfOrig:TextField;
    private var tfDest:TextField;
    private var tfOrigCity:TextField;
    private var tfDestCity:TextField;
    private var tfType:TextField;
    private var tfAlt:TextField;
    private var tfSpd:TextField;
    private var tfDist:TextField;
    private var tfReg:TextField;
    private var tfPrev:TextField;
    private var tfCounter:TextField;
    private var tfNext:TextField;
    private var tfStandby:TextField;
    private var tfStandbySub:TextField;

    private var dataUrl:String;
    private var flights:Array;
    private var selectedIdx:Number;
    private var selectedCs:String;
    private var weatherTemp:String;
    private var weatherCond:String;
    private var hasConnected:Boolean;
    private var lastOkMs:Number;
    private var isLoading:Boolean;
    private var loadStartMs:Number;
    private var pollId:Number;
    private var xmlLoader:XML;
    private var destroyed:Boolean;

    public static function main(mc:MovieClip):Void {
        var app:LedBoardWidget = new LedBoardWidget(mc);
        mc._ledBoardWidgetApp = app;
    }

    public function LedBoardWidget(mc:MovieClip) {
        this.rootMc = mc;
        this.flights = [];
        this.selectedIdx = 0;
        this.selectedCs = "";
        this.weatherTemp = "--";
        this.weatherCond = "";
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

        var self:LedBoardWidget = this;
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
        delete rootMc._ledBoardWidgetApp;
    }

    private function buildLayers():Void {
        bgMc = rootMc.createEmptyMovieClip("bgMc", 1);
        drawRect(bgMc, 0, 0, STAGE_W, STAGE_H, 0x000000, 100);

        logoMc = rootMc.createEmptyMovieClip("logoMc", 2);
        logoLineMc = rootMc.createEmptyMovieClip("logoLineMc", 3);
        arrowMc = rootMc.createEmptyMovieClip("arrowMc", 4);
        dotsMc = rootMc.createEmptyMovieClip("dotsMc", 5);
        statusDotMc = rootMc.createEmptyMovieClip("statusDotMc", 6);

        // Dotted divider line at y=334
        var x:Number;
        for (x = 28; x < STAGE_W - 28; x += 10) {
            drawRect(dotsMc, x, 334, 4, 4, 0x96A2AF, 100);
        }
        drawRouteArrow(400, 206);

        tfLogoText = makeText("tfLogoText", 9, 25, 30, 90, 70, "ArialBold", 44, 0xFAFCFF, "center");
        tfBrand = makeText("tfBrand", 10, 130, 16, 425, 68, "ArialBold", 52, 0xF0B937, "left");
        tfBrandSub = makeText("tfBrandSub", 11, 130, 80, 425, 42, "ArialReg", 26, 0xCAD4E0, "left");
        tfFlt = makeText("tfFlt", 12, 530, 26, 240, 64, "ArialBold", 44, 0xFAFCFF, "right");

        tfOrig = makeText("tfOrig", 13, 26, 134, 335, 130, "ArialBold", 100, 0xFAFCFF, "left");
        tfDest = makeText("tfDest", 14, 439, 134, 335, 130, "ArialBold", 100, 0xFAFCFF, "right");

        tfOrigCity = makeText("tfOrigCity", 15, 26, 268, 360, 52, "ArialBold", 32, 0xCAD4E0, "left");
        tfDestCity = makeText("tfDestCity", 16, 414, 268, 360, 52, "ArialBold", 32, 0xCAD4E0, "right");

        tfType = makeText("tfType", 17, 26, 360, 155, 58, "ArialBold", 36, 0xFAFCFF, "left");
        tfAlt = makeText("tfAlt", 18, 182, 360, 360, 58, "ArialBold", 36, 0xFAFCFF, "center");
        tfSpd = makeText("tfSpd", 19, 540, 360, 234, 58, "ArialBold", 36, 0xFAFCFF, "right");

        tfDist = makeText("tfDist", 20, 26, 436, 385, 58, "ArialBold", 36, 0xCAD4E0, "left");
        tfReg = makeText("tfReg", 21, 414, 436, 360, 58, "ArialBold", 36, 0xCAD4E0, "right");

        tfPrev = makeText("tfPrev", 22, 26, 536, 175, 42, "ArialBold", 24, 0x6C7A89, "left");
        tfCounter = makeText("tfCounter", 23, 236, 530, 328, 48, "ArialBold", 32, 0xF0B937, "center");
        tfNext = makeText("tfNext", 24, 599, 536, 175, 42, "ArialBold", 24, 0x6C7A89, "right");

        tfStandby = makeText("tfStandby", 25, 24, 220, 752, 94, "ArialBold", 60, 0xF0B937, "center");
        tfStandbySub = makeText("tfStandbySub", 26, 24, 330, 752, 60, "ArialReg", 34, 0xCAD4E0, "center");

        hitLeftMc = makeHitZone("hitLeftMc", 40, 0, 44, 400, STAGE_H - 44);
        hitRightMc = makeHitZone("hitRightMc", 41, 400, 44, 400, STAGE_H - 44);
        var self:LedBoardWidget = this;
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
        for (i = 1; i < pts.length; i++) {
            mc.lineTo(pts[i][0], pts[i][1]);
        }
        mc.lineTo(pts[0][0], pts[0][1]);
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

    private function drawEllipseOutline(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number, thickness:Number, color:Number):Void {
        var c:Number = 0.4142135624;
        var s:Number = 0.7071067812;
        mc.lineStyle(thickness, color, 100);
        mc.moveTo(cx + rx, cy);
        mc.curveTo(cx + rx, cy + c * ry, cx + s * rx, cy + s * ry);
        mc.curveTo(cx + c * rx, cy + ry, cx, cy + ry);
        mc.curveTo(cx - c * rx, cy + ry, cx - s * rx, cy + s * ry);
        mc.curveTo(cx - rx, cy + c * ry, cx - rx, cy);
        mc.curveTo(cx - rx, cy - c * ry, cx - s * rx, cy - s * ry);
        mc.curveTo(cx - c * rx, cy - ry, cx, cy - ry);
        mc.curveTo(cx + c * rx, cy - ry, cx + s * rx, cy - s * ry);
        mc.curveTo(cx + rx, cy - c * ry, cx + rx, cy);
        mc.lineStyle();
    }

    private function drawRouteArrow(ax:Number, ay:Number):Void {
        arrowMc.clear();
        drawRect(arrowMc, ax - 32, ay - 4, 54, 8, 0xFAFCFF, 100);
        drawPoly(arrowMc, [[ax + 38, ay], [ax + 15, ay - 15], [ax + 15, ay + 15]], 0xFAFCFF);
    }

    private function getBrandColor(cs:String, airline:String):Number {
        var uCs:String = cs.toUpperCase();
        var uAl:String = airline.toUpperCase();
        if (uCs.indexOf("FFT") == 0 || uAl.indexOf("FRONTIER") >= 0) return 0x2EB973;
        if (uCs.indexOf("UAL") == 0 || uAl.indexOf("UNITED") >= 0) return 0x419BFA;
        if (uCs.indexOf("SWA") == 0 || uAl.indexOf("SOUTHWEST") >= 0) return 0xF5B92D;
        if (uCs.indexOf("DAL") == 0 || uAl.indexOf("DELTA") >= 0) return 0xEB4852;
        if (uCs.indexOf("AAL") == 0 || uAl.indexOf("AMERICAN") >= 0) return 0x5FC8FA;
        if (uCs.indexOf("SKW") == 0 || uAl.indexOf("SKYWEST") >= 0) return 0x55AAF0;
        if (uCs.indexOf("ASA") == 0 || uAl.indexOf("ALASKA") >= 0) return 0x38CDC0;
        if (uCs.indexOf("JBU") == 0 || uAl.indexOf("JETBLUE") >= 0) return 0x4498FC;
        if (uCs.indexOf("NKS") == 0 || uAl.indexOf("SPIRIT") >= 0) return 0xFCD420;
        if (uCs.indexOf("AAY") == 0 || uAl.indexOf("ALLEGIANT") >= 0) return 0xFCA826;
        if (uCs.indexOf("FDX") == 0 || uAl.indexOf("FEDEX") >= 0) return 0xA56CFC;
        if (uCs.indexOf("UPS") == 0 || uAl.indexOf("UPS") >= 0) return 0xF8BE2A;
        if (uCs.indexOf("SCX") == 0 || uAl.indexOf("SUN COUNTRY") >= 0) return 0xF8942A;
        if (uAl.indexOf("AMBULANCE") >= 0 || uAl.indexOf("MEDEVAC") >= 0) return 0xEB464B;
        return 0xF0B937;
    }

    private function formatFlightNum(cs:String):String {
        var u:String = cs.toUpperCase();
        if (u.length > 3) {
            var p:String = u.substr(0, 3);
            var num:String = u.substr(3);
            var c0:Number = num.charCodeAt(0);
            if (c0 >= 48 && c0 <= 57) {
                if (p == "FFT") return "F9 " + num;
                if (p == "UAL") return "UA " + num;
                if (p == "SWA") return "WN " + num;
                if (p == "DAL") return "DL " + num;
                if (p == "AAL") return "AA " + num;
                if (p == "ASA") return "AS " + num;
                if (p == "JBU") return "B6 " + num;
                if (p == "NKS") return "NK " + num;
                if (p == "AAY") return "G4 " + num;
            }
        }
        return u.substr(0, 8);
    }

    private function drawAirlineLogo(x:Number, y:Number, ac:Object, brandCol:Number):Void {
        logoMc.removeMovieClip();
        logoMc = rootMc.createEmptyMovieClip("logoMc", 2);
        tfLogoText._visible = false;
        AirlineLogos.draw(logoMc, x, y, 90, ac.cs, ac.airline, ac.type, ac.cat, ac.heli, ac.med, brandCol);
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

            if (rootNode.attributes.temp != undefined) weatherTemp = String(rootNode.attributes.temp);
            if (rootNode.attributes.cond != undefined) weatherCond = String(rootNode.attributes.cond);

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
                    airline: (a.airline != undefined) ? String(a.airline) : "AIRCRAFT",
                    orig: (a.orig != undefined) ? String(a.orig) : "---",
                    dest: (a.dest != undefined) ? String(a.dest) : "---",
                    ocity: (a.ocity != undefined) ? String(a.ocity) : "",
                    dcity: (a.dcity != undefined) ? String(a.dcity) : "",
                    altnum: (a.altnum != undefined) ? String(a.altnum) : "--",
                    spd: (a.spd != undefined) ? String(a.spd).toUpperCase() : "-- MPH",
                    distmi: (a.distmi != undefined) ? String(Math.round(Number(a.distmi))) : "--",
                    bear: (a.bear != undefined) ? String(a.bear) : "",
                    type: (a.type != undefined) ? String(a.type) : "---",
                    cat: (a.cat != undefined) ? String(a.cat) : "",
                    heli: (a.heli != undefined) ? (String(a.heli) == "1") : false,
                    med: (a.med != undefined) ? (String(a.med) == "1") : false,
                    vrate: (a.vrate != undefined) ? Number(a.vrate) : 0
                });
            }
            flights = parsed;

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
        if (flights.length <= 1) return;
        selectedIdx = (selectedIdx + delta) % flights.length;
        if (selectedIdx < 0) selectedIdx += flights.length;
        selectedCs = (selectedIdx == 0) ? "" : flights[selectedIdx].cs;
        render();
    }

    private function setBoardVisible(vis:Boolean):Void {
        logoMc._visible = vis;
        logoLineMc._visible = vis;
        arrowMc._visible = vis;
        dotsMc._visible = vis;
        tfBrand._visible = vis;
        tfBrandSub._visible = vis;
        tfFlt._visible = vis;
        tfOrig._visible = vis;
        tfDest._visible = vis;
        tfOrigCity._visible = vis;
        tfDestCity._visible = vis;
        tfType._visible = vis;
        tfAlt._visible = vis;
        tfSpd._visible = vis;
        tfDist._visible = vis;
        tfReg._visible = vis;
        tfPrev._visible = vis;
        tfCounter._visible = vis;
        tfNext._visible = vis;
        if (!vis) tfLogoText._visible = false;

        tfStandby._visible = !vis;
        tfStandbySub._visible = !vis;
    }

    private function render():Void {
        var now:Number = (new Date()).getTime();
        var isLive:Boolean = hasConnected && ((now - lastOkMs) < 12000);
        statusDotMc.clear();
        drawEllipse(statusDotMc, 780, 20, 7, 7, isLive ? 0x2DB86A : 0xD98A2B, 100);

        if (flights.length == 0) {
            setBoardVisible(false);
            tfStandby.text = hasConnected ? "CLEAR SKIES" : "WAITING...";
            tfStandbySub.text = hasConnected ? (weatherTemp + "F  " + weatherCond) : "127.0.0.1:8080/flight.xml";
            return;
        }

        if (selectedIdx >= flights.length) selectedIdx = 0;
        var ac:Object = flights[selectedIdx];
        setBoardVisible(true);

        var brandCol:Number = getBrandColor(ac.cs, ac.airline);
        drawAirlineLogo(25, 20, ac, brandCol);

        var parts:Array = ac.airline.toUpperCase().split(" ");
        var title:String = (parts.length > 0 && parts[0].length > 0) ? parts[0].substr(0, 11) : "AIRCRAFT";
        var sub:String = "";
        var i:Number;
        for (i = 1; i < parts.length; i++) {
            sub += (sub.length > 0 ? " " : "") + parts[i];
        }
        tfBrand.textColor = brandCol;
        tfBrand.text = title;
        tfBrandSub.text = sub.substr(0, 18);
        tfFlt.text = formatFlightNum(ac.cs);

        tfOrig.text = ac.orig.substr(0, 4);
        tfDest.text = ac.dest.substr(0, 4);
        tfOrigCity.text = ((ac.ocity.length > 0) ? ac.ocity : ac.orig).substr(0, 14).toUpperCase();
        tfDestCity.text = ((ac.dcity.length > 0) ? ac.dcity : ac.dest).substr(0, 14).toUpperCase();

        var arrow:String = (ac.vrate > 250) ? "^ " : ((ac.vrate < -250) ? "v " : "");
        tfType.text = (ac.type.length > 0) ? ac.type.substr(0, 4) : "---";
        tfAlt.text = arrow + ac.altnum + " FT";
        tfSpd.text = ac.spd;
        tfDist.text = ac.distmi + " MI " + ac.bear;
        tfReg.text = ((ac.reg.length > 0) ? ac.reg : ac.cs).substr(0, 8);

        tfCounter.textColor = brandCol;
        tfCounter.text = "#" + (selectedIdx + 1) + "/" + flights.length;
        tfPrev.text = (flights.length > 1) ? "< PREV" : "";
        tfNext.text = (flights.length > 1) ? "NEXT >" : "";
    }
}
