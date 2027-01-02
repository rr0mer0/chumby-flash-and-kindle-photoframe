class LedWallWidget {
    private static var STAGE_W:Number = 800;
    private static var STAGE_H:Number = 600;
    private static var POLL_MS:Number = 4000;
    private static var REQ_TIMEOUT_MS:Number = 6000;

    private var rootMc:MovieClip;
    private var bgMc:MovieClip;
    private var frameLineMc:MovieClip;
    private var emblemMc:MovieClip;
    private var dotsMc:MovieClip;
    private var hitLeftMc:MovieClip;
    private var hitRightMc:MovieClip;

    private var tfOrigCity:TextField;
    private var tfDestCity:TextField;
    private var tfFooter:TextField;
    private var tfRank:TextField;

    private var glyphs:Object;
    private var dataUrl:String;
    private var flights:Array;
    private var selectedIdx:Number;
    private var selectedCs:String;
    private var wTemp:String;
    private var wCond:String;
    private var hasConnected:Boolean;
    private var lastOkMs:Number;
    private var isLoading:Boolean;
    private var loadStartMs:Number;
    private var pollId:Number;
    private var xmlLoader:XML;
    private var destroyed:Boolean;
    private var lastTs:String;
    private var lastRenderKey:String;
    private var lastEmblemKey:String;

    public static function main(mc:MovieClip):Void {
        var app:LedWallWidget = new LedWallWidget(mc);
        mc._ledWallApp = app;
    }

    public function LedWallWidget(mc:MovieClip) {
        this.rootMc = mc;
        this.flights = [];
        this.selectedIdx = 0;
        this.selectedCs = "";
        this.wTemp = "--";
        this.wCond = "";
        this.hasConnected = false;
        this.lastOkMs = 0;
        this.isLoading = false;
        this.loadStartMs = 0;
        this.destroyed = false;
        this.lastTs = "";
        this.lastRenderKey = "";
        this.lastEmblemKey = "";

        if (_root.dataUrl != undefined && String(_root.dataUrl).length > 0) {
            this.dataUrl = String(_root.dataUrl);
        } else {
            this.dataUrl = "http://127.0.0.1:8080/flight.xml";
        }

        initGlyphs();
        Stage.scaleMode = "noScale";
        Stage.align = "TL";

        buildLayers();
        render();

        var self:LedWallWidget = this;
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
        delete rootMc._ledWallApp;
    }

    private function initGlyphs():Void {
        glyphs = new Object();
        glyphs["A"] = [14,17,17,31,17,17,17]; glyphs["B"] = [30,17,17,30,17,17,30]; glyphs["C"] = [14,17,16,16,16,17,14];
        glyphs["D"] = [28,18,17,17,17,18,28]; glyphs["E"] = [31,16,16,30,16,16,31]; glyphs["F"] = [31,16,16,30,16,16,16];
        glyphs["G"] = [14,17,16,23,17,17,15]; glyphs["H"] = [17,17,17,31,17,17,17]; glyphs["I"] = [14,4,4,4,4,4,14];
        glyphs["J"] = [7,2,2,2,2,18,12];      glyphs["K"] = [17,18,20,24,20,18,17]; glyphs["L"] = [16,16,16,16,16,16,31];
        glyphs["M"] = [17,27,21,21,17,17,17]; glyphs["N"] = [17,25,21,19,17,17,17]; glyphs["O"] = [14,17,17,17,17,17,14];
        glyphs["P"] = [30,17,17,30,16,16,16]; glyphs["Q"] = [14,17,17,17,21,18,13]; glyphs["R"] = [30,17,17,30,20,18,17];
        glyphs["S"] = [15,16,16,14,1,1,30];   glyphs["T"] = [31,4,4,4,4,4,4];       glyphs["U"] = [17,17,17,17,17,17,14];
        glyphs["V"] = [17,17,17,17,17,10,4];  glyphs["W"] = [17,17,17,21,21,27,17]; glyphs["X"] = [17,17,10,4,10,17,17];
        glyphs["Y"] = [17,17,10,4,4,4,4];     glyphs["Z"] = [31,1,2,4,8,16,31];     glyphs["0"] = [14,17,19,21,25,17,14];
        glyphs["1"] = [4,12,4,4,4,4,14];      glyphs["2"] = [14,17,1,6,8,16,31];    glyphs["3"] = [30,1,1,14,1,1,30];
        glyphs["4"] = [2,6,10,18,31,2,2];     glyphs["5"] = [31,16,30,1,1,17,14];   glyphs["6"] = [14,16,30,17,17,17,14];
        glyphs["7"] = [31,1,2,4,8,8,8];       glyphs["8"] = [14,17,17,14,17,17,14]; glyphs["9"] = [14,17,17,15,1,1,14];
        glyphs["-"] = [0,0,0,14,0,0,0];       glyphs[":"] = [0,4,4,0,4,4,0];        glyphs["."] = [0,0,0,0,0,12,12];
        glyphs["/"] = [1,2,2,4,8,8,16];       glyphs["+"] = [0,4,4,31,4,4,0];       glyphs[" "] = [0,0,0,0,0,0,0];
    }

    private function buildLayers():Void {
        bgMc = rootMc.createEmptyMovieClip("bgMc", 1);
        frameLineMc = rootMc.createEmptyMovieClip("frameLineMc", 2);
        emblemMc = rootMc.createEmptyMovieClip("emblemMc", 3);
        dotsMc = rootMc.createEmptyMovieClip("dotsMc", 5);

        drawRect(bgMc, 0, 0, STAGE_W, STAGE_H, 0x080A0E, 100);
        frameLineMc.lineStyle(2, 0x2D3746, 100);
        frameLineMc.moveTo(8, 8);
        frameLineMc.lineTo(STAGE_W - 8, 8);
        frameLineMc.lineTo(STAGE_W - 8, STAGE_H - 8);
        frameLineMc.lineTo(8, STAGE_H - 8);
        frameLineMc.lineTo(8, 8);

        tfOrigCity = makeText("tfOrigCity", 10, 282, 162, 200, 30, "ArialBold", 20, 0x82CDFF, "left");
        tfDestCity = makeText("tfDestCity", 11, 492, 162, 284, 30, "ArialBold", 20, 0x82CDFF, "left");
        tfFooter = makeText("tfFooter", 12, 24, 560, 600, 26, "ArialReg", 15, 0x6E87A5, "left");
        tfRank = makeText("tfRank", 13, 626, 550, 150, 34, "ArialBold", 24, 0xFFCD41, "right");

        hitLeftMc = makeHitZone("hitLeftMc", 40, 0, 44, 400, STAGE_H - 44);
        hitRightMc = makeHitZone("hitRightMc", 41, 400, 44, 400, STAGE_H - 44);
        var self:LedWallWidget = this;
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

    private function drawEllipseFill(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number, segs:Number, color:Number):Void {
        mc.beginFill(color, 100);
        mc.moveTo(cx + rx, cy);
        var i:Number;
        for (i = 1; i <= segs; i++) {
            var a:Number = (i / segs) * Math.PI * 2;
            mc.lineTo(cx + Math.cos(a) * rx, cy + Math.sin(a) * ry);
        }
        mc.endFill();
    }

    private function drawEllipseStroke(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number, segs:Number, thick:Number, color:Number):Void {
        mc.lineStyle(thick, color, 100);
        mc.moveTo(cx + rx, cy);
        var i:Number;
        for (i = 1; i <= segs; i++) {
            var a:Number = (i / segs) * Math.PI * 2;
            mc.lineTo(cx + Math.cos(a) * rx, cy + Math.sin(a) * ry);
        }
    }

    private function drawLedText(x:Number, y:Number, text:String, color:Number, pitchX:Number, pitchY:Number, gapCols:Number):Void {
        var u:String = text.toUpperCase();
        var dotW:Number = Math.max(3, pitchX - 2);
        var dotH:Number = Math.max(3, pitchY - 2);
        var cx:Number = x;
        var i:Number;
        // Single batched fill for all disjoint LED squares (cuts ~900 Flash fill objects to ~8!)
        dotsMc.beginFill(color, 100);
        for (i = 0; i < u.length; i++) {
            var ch:String = u.charAt(i);
            var rows:Array = glyphs[ch];
            if (rows == undefined) rows = glyphs[" "];
            var r:Number;
            for (r = 0; r < 7; r++) {
                var bits:Number = rows[r];
                var c:Number;
                for (c = 0; c < 5; c++) {
                    if ((bits & (1 << (4 - c))) != 0) {
                        var px:Number = cx + c * pitchX;
                        var py:Number = y + r * pitchY;
                        if (px < STAGE_W - 14 && py < STAGE_H - 14) {
                            dotsMc.moveTo(px, py);
                            dotsMc.lineTo(px + dotW, py);
                            dotsMc.lineTo(px + dotW, py + dotH);
                            dotsMc.lineTo(px, py + dotH);
                            dotsMc.lineTo(px, py);
                        }
                    }
                }
            }
            cx += ((ch == " ") ? 3 : (5 + gapCols)) * pitchX;
        }
        dotsMc.endFill();
    }

    private function drawAirlineEmblem(x:Number, y:Number, size:Number, ac:Object):Void {
        emblemMc.removeMovieClip();
        emblemMc = rootMc.createEmptyMovieClip("emblemMc", 3);
        AirlineLogos.draw(emblemMc, x, y, size, ac.cs, ac.airline, ac.type, ac.cat, ac.heli, ac.med, 0x58B4F8);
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

            if (rootNode.attributes.ts != undefined) lastTs = String(rootNode.attributes.ts);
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
                    airline: (a.airline != undefined) ? String(a.airline) : "",
                    orig: (a.orig != undefined) ? String(a.orig) : "FNL",
                    dest: (a.dest != undefined) ? String(a.dest) : "LCL",
                    ocity: (a.ocity != undefined) ? String(a.ocity) : "",
                    dcity: (a.dcity != undefined) ? String(a.dcity) : "",
                    altft: (a.altft != undefined) ? Number(a.altft) : 0,
                    spd: (a.spd != undefined) ? String(a.spd).toUpperCase() : "0 MPH",
                    distmi: (a.distmi != undefined) ? String(a.distmi) : "0.0",
                    bear: (a.bear != undefined) ? String(a.bear).toUpperCase() : "",
                    type: (a.type != undefined) ? String(a.type) : "",
                    cat: (a.cat != undefined) ? String(a.cat) : "",
                    vrate: (a.vrate != undefined) ? Number(a.vrate) : 0,
                    heli: (a.heli != undefined) ? (String(a.heli) == "1") : false,
                    med: (a.med != undefined) ? (String(a.med) == "1") : false
                });
            }
            flights = parsed;

            if (selectedCs.length > 0) {
                var matched:Number = -1;
                var limit:Number = (flights.length < 10) ? flights.length : 10;
                for (i = 0; i < limit; i++) {
                    if (flights[i].cs == selectedCs) { matched = i; break; }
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
        var maxCount:Number = (flights.length < 10) ? flights.length : 10;
        if (maxCount <= 1) return;
        selectedIdx = (selectedIdx + delta) % maxCount;
        if (selectedIdx < 0) selectedIdx += maxCount;
        selectedCs = (selectedIdx == 0) ? "" : flights[selectedIdx].cs;
        render();
    }

    private function formatClock():String {
        var d:Date = new Date();
        var h:Number = d.getHours();
        var m:Number = d.getMinutes();
        var ampm:String = (h >= 12) ? "PM" : "AM";
        var h12:Number = h % 12;
        if (h12 == 0) h12 = 12;
        var mStr:String = (m < 10) ? ("0" + m) : String(m);
        return h12 + ":" + mStr + " " + ampm;
    }

    private function render():Void {
        if (destroyed) return;
        var now:Number = (new Date()).getTime();
        var isLive:Boolean = hasConnected && ((now - lastOkMs) < 12000);
        var statusTxt:String = isLive ? ("LIVE (" + flights.length + " AC)") : "CONNECTING...";
        tfFooter.text = statusTxt + "  |  " + wTemp + "F " + wCond + "  |  " + formatClock();

        if (flights.length == 0) {
            var emptyKey:String = "EMPTY|" + (hasConnected ? "1" : "0");
            if (emptyKey == lastRenderKey) return;
            lastRenderKey = emptyKey;
            lastEmblemKey = "";
            dotsMc.clear();
            emblemMc.removeMovieClip();
            emblemMc = rootMc.createEmptyMovieClip("emblemMc", 3);
            tfOrigCity.text = "";
            tfDestCity.text = "";
            tfRank.text = "";
            drawLedText(48, 240, hasConnected ? "SCANNING SKY..." : "WAITING...", 0xFFB92D, 7, 8, 1);
            return;
        }

        var maxCount:Number = (flights.length < 10) ? flights.length : 10;
        if (selectedIdx >= maxCount) selectedIdx = 0;
        var ac:Object = flights[selectedIdx];

        var alParts:Array = ac.airline.split(" ");
        var title:String = (alParts.length > 0 && alParts[0].length > 0) ? alParts[0].substr(0, 10) : ac.cs.substr(0, 10);
        var routeStr:String = (ac.orig.length > 0 && ac.dest.length > 0 && ac.orig != "..." && ac.dest != "...") ? (ac.orig + "-" + ac.dest) : "IN FLIGHT";
        var model:String = (ac.type.length > 0) ? ac.type.substr(0, 4) : (ac.heli ? "HELI" : "ACFT");

        var altK:String;
        if (ac.altft >= 1000) {
            var tenths:Number = Math.round(ac.altft / 100.0);
            altK = Math.floor(tenths / 10) + "." + (tenths % 10) + "K FT";
        } else {
            altK = Math.round(ac.altft) + " FT";
        }
        var vrFps:Number = Math.round(ac.vrate / 60.0);
        var vrStr:String = (vrFps > 0) ? ("+" + vrFps + " FT/S") : (vrFps + " FT/S");
        var dstStr:String = "DST:" + ac.distmi + " MI" + ((ac.bear.length > 0) ? (" " + ac.bear) : "");

        var rKey:String = title + "|" + routeStr + "|" + model + "|" + ac.cs + "|" + altK + "|" + ac.spd + "|" + dstStr + "|" + vrStr + "|" + selectedIdx + "|" + maxCount;
        if (rKey == lastRenderKey) return;
        lastRenderKey = rKey;

        var eKey:String = ac.cs.substr(0, 3) + "|" + ac.airline + "|" + ac.type + "|" + ac.cat + "|" + (ac.heli ? "1" : "0") + "|" + (ac.med ? "1" : "0");
        if (eKey != lastEmblemKey) {
            lastEmblemKey = eKey;
            drawAirlineEmblem(26, 26, 224, ac);
        }

        dotsMc.clear();
        drawLedText(278, 26, title, 0xF5F8FF, 8, 8, 1);
        drawLedText(278, 96, routeStr.substr(0, 10), 0xF5F8FF, 8, 8, 1);
        tfOrigCity.text = (ac.ocity.length > 0) ? ac.ocity.substr(0, 14) : "Local";
        tfDestCity.text = (ac.dcity.length > 0) ? ac.dcity.substr(0, 14) : "Flight";
        drawLedText(278, 202, model, 0xF5F8FF, 6, 8, 1);
        drawLedText(466, 202, ac.cs.substr(0, 7), 0xFFCD41, 6, 8, 1);

        drawLedText(26,  312, "ALT:" + altK, 0xF5F8FF, 5, 8, 1);
        drawLedText(434, 312, "SPD:" + ac.spd, 0xF5F8FF, 5, 8, 1);
        drawLedText(26,  420, dstStr, 0xF5F8FF, 5, 8, 1);
        drawLedText(434, 420, "VR:" + vrStr, 0xF5F8FF, 5, 8, 1);

        tfRank.text = "(#" + (selectedIdx + 1) + "/" + maxCount + ")";
    }
}
