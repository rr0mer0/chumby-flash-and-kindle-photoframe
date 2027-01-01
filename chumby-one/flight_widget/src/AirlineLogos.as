class AirlineLogos {
    // Shared high-detail vector airline & aircraft emblem renderer for LED Board (90x90) and LED Wall (224x224).
    // Authored in a clean 100x100 local coordinate space (0..100, center 50,50) and scaled uniformly.
    // Strictly separates fillMc (beginFill only) and lineMc (lineStyle only) for Flash Lite safety.

    public static function draw(container:MovieClip, x:Number, y:Number, size:Number,
                                cs:String, airline:String, atype:String, cat:String,
                                heli:Boolean, med:Boolean, brandCol:Number):Void {
        var fillMc:MovieClip = container.createEmptyMovieClip("logoFill", 1);
        var lineMc:MovieClip = container.createEmptyMovieClip("logoLine", 2);
        var s:Number = size; // scale percentage (100 = 100px)

        fillMc._x = x;
        fillMc._y = y;
        fillMc._xscale = s;
        fillMc._yscale = s;

        lineMc._x = x;
        lineMc._y = y;
        lineMc._xscale = s;
        lineMc._yscale = s;

        var uCs:String = (cs != undefined) ? cs.toUpperCase() : "";
        var uAl:String = (airline != undefined) ? airline.toUpperCase() : "";
        var uTp:String = (atype != undefined) ? atype.toUpperCase() : "";
        var uCt:String = (cat != undefined) ? cat.toUpperCase() : "";

        // 1. Medevac / Air Ambulance
        if (med || uAl.indexOf("AMBULANCE") >= 0 || uAl.indexOf("MEDEVAC") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0xC81C28);
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.2, 0xFF7078);
            drawRect(fillMc, 39, 17, 22, 66, 0xFFFFFF);
            drawRect(fillMc, 17, 39, 66, 22, 0xFFFFFF);
            return;
        }

        // 2. United Airlines (Iconic Cropped Off-Center White-on-Blue 3D Globe Square)
        if (uCs.indexOf("UAL") == 0 || uAl.indexOf("UNITED") >= 0) {
            drawUnitedGlobe(fillMc);
            return;
        }

        // 3. Southwest Airlines (Curved Tri-Color Heart)
        if (uCs.indexOf("SWA") == 0 || uAl.indexOf("SOUTHWEST") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x162C6E);
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.0, 0x4878D8);
            // Full heart silhouette in Southwest Warm Red
            drawHeart(fillMc, 50, 53, 36, 0xE62E36);
            // Left lobe & diagonal sweep in Bold Blue
            fillMc.beginFill(0x225CD8, 100);
            fillMc.moveTo(50, 33);
            fillMc.curveTo(35, 16, 20, 29);
            fillMc.curveTo(12, 38, 18, 52);
            fillMc.lineTo(39, 75);
            fillMc.curveTo(40, 54, 50, 33);
            fillMc.endFill();
            // Right lobe & diagonal sweep in Sunrise Yellow
            fillMc.beginFill(0xF8BD24, 100);
            fillMc.moveTo(50, 33);
            fillMc.curveTo(65, 16, 80, 29);
            fillMc.curveTo(88, 38, 82, 52);
            fillMc.lineTo(66, 68);
            fillMc.curveTo(64, 48, 50, 33);
            fillMc.endFill();
            // Subtle crisp silver divider curves
            lineMc.lineStyle(2.0, 0xF0F4FA, 90);
            lineMc.moveTo(50, 33); lineMc.curveTo(40, 54, 39, 75);
            lineMc.moveTo(50, 33); lineMc.curveTo(64, 48, 66, 68);
            return;
        }

        // 4. Frontier Airlines (Stylized Forest/Lime Italic F)
        if (uCs.indexOf("FFT") == 0 || uAl.indexOf("FRONTIER") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x0F6E3C);
            // Sweeping lime lower wave
            drawPoly(fillMc, [[5, 72], [95, 52], [95, 92], [5, 92]], 0x64C244);
            // Bold italic F with speed swoosh
            drawPoly(fillMc, [
                [26, 18], [80, 18], [76, 31], [39, 31], [35, 44],
                [69, 44], [65, 56], [32, 56], [26, 82], [13, 82]
            ], 0xFAFCFF);
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.0, 0x7ED85C);
            return;
        }

        // 5. Delta Air Lines (Faceted 3D Crimson Widget)
        if (uCs.indexOf("DAL") == 0 || uAl.indexOf("DELTA") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x0E1B3D);
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.0, 0x3A548C);
            // Left dark crimson facet
            drawPoly(fillMc, [[50, 15], [14, 77], [50, 61]], 0x9C1222);
            // Right bright scarlet facet
            drawPoly(fillMc, [[50, 15], [86, 77], [50, 61]], 0xEB2638);
            // Bottom split wedge
            drawPoly(fillMc, [[50, 66], [17, 82], [50, 82]], 0x860E1C);
            drawPoly(fillMc, [[50, 66], [83, 82], [50, 82]], 0xCC1C2E);
            return;
        }

        // 6. American Airlines (Flight Symbol Blue/Red/Silver Eagle)
        if (uCs.indexOf("AAL") == 0 || uAl.indexOf("AMERICAN") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x16202E);
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.0, 0x566A82);
            // Upper blue wing
            drawPoly(fillMc, [[18, 16], [52, 16], [68, 46], [38, 46]], 0x2282E6);
            // Lower red wing
            drawPoly(fillMc, [[38, 52], [70, 52], [86, 84], [52, 84]], 0xE22430);
            // Silver eagle head & sweeping beak
            drawPoly(fillMc, [[20, 48], [58, 39], [80, 49], [66, 54], [38, 54]], 0xF0F4FA);
            drawPoly(fillMc, [[24, 53], [58, 49], [72, 52], [44, 58]], 0xB8C4D4);
            return;
        }

        // 7. Alaska Airlines (Northern Lights Aurora Ribbons)
        if (uCs.indexOf("ASA") == 0 || uAl.indexOf("ALASKA") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x0C2A58);
            drawPoly(fillMc, [[5, 76], [95, 22], [95, 42], [5, 92]], 0x22BEB4);
            drawPoly(fillMc, [[5, 56], [95, 10], [95, 22], [5, 72]], 0x82D644);
            drawPoly(fillMc, [[5, 86], [95, 42], [95, 56], [5, 95]], 0x1668B8);
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.0, 0x3AC8C0);
            return;
        }

        // 8. SkyWest Airlines (Iconic Bold Slanted Blue Wordmark + AIRLINES on Clean White Badge)
        if (uCs.indexOf("SKW") == 0 || uAl.indexOf("SKYWEST") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0xFFFFFF);
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.2, 0x004B8D);
            drawSkyWestMark(container, x, y, size);
            return;
        }

        // 9. JetBlue (Mosaic Tail Grid)
        if (uCs.indexOf("JBU") == 0 || uAl.indexOf("JETBLUE") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x0E3A88);
            var cols:Array = [0xF0F7FF, 0x4EA6F8, 0x1C6EE0, 0x56C8BE];
            var r:Number;
            var c:Number;
            for (r = 0; r < 4; r++) {
                for (c = 0; c < 4; c++) {
                    var colIdx:Number = (r * 3 + c) % 4;
                    drawRect(fillMc, 14 + c * 19, 14 + r * 19, 15, 15, cols[colIdx]);
                }
            }
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.0, 0x5CAEF8);
            return;
        }

        // 10. Spirit Airlines (Bold Yellow + Black S)
        if (uCs.indexOf("NKS") == 0 || uAl.indexOf("SPIRIT") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0xFCD614);
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.2, 0x202020);
            drawBadgeText(container, x, y, size, "spirit", 0x121212, 26);
            return;
        }

        // 11. FedEx Express (Purple & Orange Split Block)
        if (uCs.indexOf("FDX") == 0 || uAl.indexOf("FEDEX") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x4D148C);
            drawRect(fillMc, 52, 5, 43, 90, 0xFF6600);
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.0, 0xB890F0);
            drawBadgeText(container, x, y, size, "FedEx", 0xFFFFFF, 24);
            return;
        }

        // 12. UPS Airlines (Pullman Brown & Gold Heraldic Shield)
        if (uCs.indexOf("UPS") == 0 || uAl.indexOf("UPS") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x26140B);
            drawPoly(fillMc, [[18, 16], [82, 16], [82, 56], [50, 86], [18, 56]], 0xF6BE18);
            drawPoly(fillMc, [[23, 21], [77, 21], [77, 54], [50, 80], [23, 54]], 0x422414);
            drawPoly(fillMc, [[23, 21], [77, 21], [77, 30], [23, 38]], 0xF6BE18);
            drawBadgeText(container, x, y + Math.round(size * 0.07), size, "UPS", 0xF6BE18, 25);
            return;
        }

        // 13. Air Canada (Black Rondelle + Red Maple Leaf)
        if (uCs.indexOf("ACA") == 0 || uAl.indexOf("AIR CANADA") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x121418);
            drawCircleFill(fillMc, 50, 50, 36, 36, 32, 0xDC242C);
            drawCircleStroke(lineMc, 50, 50, 36, 32, 2.0, 0xFF6B70);
            drawPoly(fillMc, [
                [50, 22], [56, 38], [72, 34], [64, 48], [74, 54],
                [56, 60], [53, 74], [47, 74], [44, 60], [26, 54],
                [36, 48], [28, 34], [44, 38]
            ], 0xFFFFFF);
            return;
        }

        // 14. Allegiant / Sun Country (Sunburst & Horizon)
        if (uCs.indexOf("AAY") == 0 || uAl.indexOf("ALLEGIANT") >= 0 || uCs.indexOf("SCX") == 0 || uAl.indexOf("SUN COUNTRY") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x123C7C);
            drawCircleFill(fillMc, 50, 54, 24, 24, 24, 0xF8A620);
            drawCircleFill(fillMc, 50, 54, 15, 15, 20, 0xFCD634);
            drawPoly(fillMc, [[8, 66], [92, 66], [92, 92], [8, 92]], 0x1852A8);
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.0, 0xF8B838);
            return;
        }

        // 15. Lufthansa (Navy Medallion + Soaring Crane)
        if (uCs.indexOf("DLH") == 0 || uAl.indexOf("LUFTHANSA") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x0B1E48);
            drawCircleStroke(lineMc, 50, 50, 34, 32, 3.0, 0xFFFFFF);
            drawPoly(fillMc, [[24, 56], [54, 46], [78, 36], [56, 52], [32, 64]], 0xFFFFFF);
            drawPoly(fillMc, [[40, 48], [62, 34], [52, 50]], 0xF4BE24);
            return;
        }

        // 16. British Airways (Navy + Red/White Speedmarque Ribbon)
        if (uCs.indexOf("BAW") == 0 || uAl.indexOf("BRITISH") >= 0) {
            drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, 0x12265A);
            drawPoly(fillMc, [[14, 46], [56, 36], [86, 42], [74, 52], [44, 48], [14, 54]], 0xE22434);
            drawPoly(fillMc, [[22, 60], [64, 54], [84, 58], [66, 66], [34, 66]], 0xF2F6FC);
            drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.0, 0x4C72B8);
            return;
        }

        // 17. Crisp Architectural Aircraft Emblem for GA / Private / Helicopter / Regional!
        var isProp:Boolean = (uCt == "A1" ||
            uTp.indexOf("C15") == 0 || uTp.indexOf("C17") == 0 || uTp.indexOf("C18") == 0 ||
            uTp.indexOf("C20") == 0 || uTp.indexOf("SR2") == 0 || uTp.indexOf("PA2") == 0 ||
            uTp.indexOf("PA3") == 0 || uTp.indexOf("PA4") == 0 || uTp.indexOf("BE3") == 0 ||
            uTp.indexOf("PC1") == 0 || uTp.indexOf("RV") == 0 || uTp.indexOf("L8") == 0);
        var bgC:Number = heli ? 0x104834 : (isProp ? 0x143058 : 0x18263C);
        var rimC:Number = heli ? 0x4CE0A0 : ((brandCol != undefined && brandCol > 0) ? brandCol : 0x58B4F8);

        drawRoundedRectFill(fillMc, 3, 3, 94, 94, 14, bgC);
        drawRoundedRectStroke(lineMc, 3, 3, 94, 94, 14, 2.2, rimC);
        // Subtle aviation compass ring inside badge
        drawCircleStroke(lineMc, 50, 50, 37, 32, 1.2, 0x3A5E82);

        if (heli) {
            // Crisp side-profile helicopter emblem
            drawRect(fillMc, 14, 28, 72, 3.5, 0xE8F6FF);
            drawRect(fillMc, 48, 29, 4, 10, 0xE8F6FF);
            drawPoly(fillMc, [[14, 48], [40, 46], [40, 53], [14, 52]], 0xF0F8FF);
            drawPoly(fillMc, [[10, 38], [18, 38], [21, 55], [13, 55]], rimC);
            drawCircleFill(fillMc, 55, 51, 21, 12, 20, 0xF5FAFF);
            drawPoly(fillMc, [[58, 42], [72, 46], [74, 52], [58, 52]], 0x1A344E);
            lineMc.lineStyle(2.5, 0xC4DCEB, 100);
            lineMc.moveTo(42, 62); lineMc.lineTo(39, 71);
            lineMc.moveTo(64, 62); lineMc.lineTo(67, 71);
            lineMc.moveTo(31, 71); lineMc.lineTo(77, 71);
        } else if (isProp) {
            // Crisp Cessna / GA high-wing silhouette emblem
            drawPoly(fillMc, [[14, 48], [11, 28], [19, 28], [29, 46]], rimC);
            drawPoly(fillMc, [[14, 48], [46, 39], [66, 39], [77, 45], [84, 47], [84, 56], [68, 59], [44, 59], [14, 53]], 0xF4F8FC);
            drawPoly(fillMc, [[16, 51], [83, 52], [83, 55], [16, 53]], rimC);
            drawRect(fillMc, 42, 35, 26, 4.5, 0xC8D8E8);
            drawPoly(fillMc, [[51, 41], [65, 41], [73, 46], [51, 46]], 0x1B324C);
            drawPoly(fillMc, [[84, 47], [90, 50], [90, 53], [84, 55]], 0xE2343A);
            drawRect(fillMc, 90, 34, 2.5, 34, 0xB8C8D8);
            lineMc.lineStyle(2.2, 0xC8D8E8, 100);
            lineMc.moveTo(74, 58); lineMc.lineTo(77, 68);
            lineMc.moveTo(52, 59); lineMc.lineTo(50, 68);
            drawCircleFill(fillMc, 77, 70, 4, 4, 10, 0xD8E4F0);
            drawCircleFill(fillMc, 50, 70, 4, 4, 10, 0xD8E4F0);
        } else {
            // Crisp top-down swept-wing jetliner silhouette pointing NE (45 deg)
            drawPoly(fillMc, [
                [76, 24], [67, 37], [74, 68], [67, 72], [53, 51],
                [38, 63], [40, 76], [34, 80], [27, 68], [18, 65],
                [21, 59], [34, 60], [46, 46], [26, 33], [31, 26], [60, 33]
            ], 0xF2F7FF);
        }
    }

    private static function drawSkyWestMark(container:MovieClip, x:Number, y:Number, size:Number):Void {
        // Bold italicized "SkyWest" wordmark (auto-fitted + sheared via FP8 Matrix) + "AIRLINES" subtitle
        var wrap:MovieClip = container.createEmptyMovieClip("skwWrap", 3);
        var mainPt:Number = Math.round(24.0 * (size / 100.0));
        if (mainPt < 10) mainPt = 10;
        var w:Number = Math.round(size * 1.40);
        var h:Number = Math.round(mainPt * 1.50);
        var tf:TextField = wrap.createTextField("skwMain", 1, -Math.round(w / 2), -Math.round(h / 2), w, h);
        tf.embedFonts = true;
        tf.selectable = false;
        var fmt:TextFormat = new TextFormat();
        fmt.font = "ArialBold";
        fmt.size = mainPt;
        fmt.color = 0x004B8D;
        fmt.align = "center";
        fmt.bold = true;
        tf.setNewTextFormat(fmt);
        tf.text = "SkyWest";

        // Auto-fit width cleanly to 84% of badge with authentic italic shear (-0.22)
        var maxW:Number = size * 0.84;
        var sc:Number = 1.0;
        if (tf.textWidth > maxW && tf.textWidth > 0) {
            sc = maxW / tf.textWidth;
        }
        var cx:Number = x + size * 0.50;
        var cy:Number = y + size * ((size >= 50) ? 0.44 : 0.50);
        var m:flash.geom.Matrix = new flash.geom.Matrix(sc, 0, -0.22 * sc, sc * 1.08, cx, cy);
        wrap.transform.matrix = m;

        // Subtle spaced "AIRLINES" subtitle aligned right beneath "West"
        if (size >= 50) {
            var subPt:Number = Math.round(9.0 * (size / 100.0));
            if (subPt < 7) subPt = 7;
            var sw:Number = Math.round(size * 0.90);
            var sh:Number = Math.round(subPt * 1.50);
            var subWrap:MovieClip = container.createEmptyMovieClip("skwSubWrap", 4);
            var stf:TextField = subWrap.createTextField("skwSub", 1, -Math.round(sw / 2), -Math.round(sh / 2), sw, sh);
            stf.embedFonts = true;
            stf.selectable = false;
            var sfmt:TextFormat = new TextFormat();
            sfmt.font = "ArialReg";
            sfmt.size = subPt;
            sfmt.color = 0x004B8D;
            sfmt.align = "center";
            sfmt.bold = false;
            stf.setNewTextFormat(sfmt);
            stf.text = (size >= 80) ? "A I R L I N E S" : "AIRLINES";
            var subMaxW:Number = size * 0.58;
            var ssc:Number = 1.0;
            if (stf.textWidth > subMaxW && stf.textWidth > 0) {
                ssc = subMaxW / stf.textWidth;
            }
            var sm:flash.geom.Matrix = new flash.geom.Matrix(ssc, 0, -0.18 * ssc, ssc, x + size * 0.62, y + size * 0.63);
            subWrap.transform.matrix = sm;
        }
    }

    // --- 3D Tilted-Sphere Cropped United Airlines Globe (Pure Clipped Polygons in fillMc) ---
    private static function drawUnitedGlobe(mc:MovieClip):Void {
        // Cobalt blue square [4..96, 4..96]
        drawRect(mc, 4, 4, 92, 92, 0x0033A0);

        // Orthographic 3D sphere projection matching Saul Bass / Lippincott United Globe
        var cx:Number = 14.0;
        var cy:Number = 83.0;
        var R:Number = 70.5;
        var px:Number = -0.60;
        var py:Number = -0.64;
        var pz:Number = 0.48;
        var pl:Number = Math.sqrt(px * px + py * py + pz * pz);
        px /= pl; py /= pl; pz /= pl;

        var ux:Number = -py;
        var uy:Number = px;
        var ul:Number = Math.sqrt(ux * ux + uy * uy);
        ux /= ul; uy /= ul;

        var vx:Number = -pz * uy;
        var vy:Number = pz * ux;
        var vz:Number = px * uy - py * ux;

        // 1. Outer horizon silhouette arc as clipped white ribbon
        var outerPts:Array = [];
        var i:Number;
        for (i = 0; i <= 48; i++) {
            var a:Number = (-115.0 + (i / 48.0) * 145.0) * Math.PI / 180.0;
            outerPts.push([cx + R * Math.cos(a), cy + R * Math.sin(a)]);
        }
        drawClippedRibbon(mc, outerPts, 1.55);

        // 2. Latitude rings (6 colatitude arcs) as clipped white ribbons
        var thetas:Array = [24, 41, 58, 76, 94, 111];
        var ti:Number;
        for (ti = 0; ti < thetas.length; ti++) {
            var th:Number = thetas[ti] * Math.PI / 180.0;
            var st:Number = Math.sin(th);
            var ct:Number = Math.cos(th);
            var seg:Array = [];
            for (i = 0; i <= 64; i++) {
                var phi:Number = (i / 64.0) * 2.0 * Math.PI;
                var sp:Number = Math.sin(phi);
                var cp:Number = Math.cos(phi);
                var x3:Number = ct * px + st * (cp * ux + sp * vx);
                var y3:Number = ct * py + st * (cp * uy + sp * vy);
                var z3:Number = ct * pz + st * (sp * vz);
                if (z3 >= -0.02) {
                    seg.push([cx + R * x3, cy + R * y3]);
                } else {
                    if (seg.length > 1) drawClippedRibbon(mc, seg, 1.35);
                    seg = [];
                }
            }
            if (seg.length > 1) drawClippedRibbon(mc, seg, 1.35);
        }

        // 3. Staggered thick white meridian tabs jutting outward across each band
        var bands:Array = [
            [6,   24, 10, 0.0, 0.72],
            [24,  41, 12, 0.5, 0.70],
            [41,  58, 14, 0.0, 0.68],
            [58,  76, 16, 0.5, 0.68],
            [76,  94, 18, 0.0, 0.68],
            [94, 111, 20, 0.5, 0.68]
        ];
        var bi:Number;
        var k:Number;
        for (bi = 0; bi < bands.length; bi++) {
            var b:Array = bands[bi];
            var t0:Number = b[0] * Math.PI / 180.0;
            var t1:Number = (b[0] + (b[1] - b[0]) * b[4]) * Math.PI / 180.0;
            var st0:Number = Math.sin(t0); var ct0:Number = Math.cos(t0);
            var st1:Number = Math.sin(t1); var ct1:Number = Math.cos(t1);
            var cnt:Number = b[2];
            var off:Number = b[3];
            var halfW:Number = (2.0 * Math.PI / cnt) * 0.19;
            for (k = 0; k < cnt; k++) {
                var pMid:Number = ((k + off) / cnt) * 2.0 * Math.PI;
                var pA:Number = pMid - halfW;
                var pB:Number = pMid + halfW;
                var spA:Number = Math.sin(pA); var cpA:Number = Math.cos(pA);
                var spB:Number = Math.sin(pB); var cpB:Number = Math.cos(pB);

                var z0:Number = ct0 * pz + st0 * (spA * vz);
                var z1:Number = ct0 * pz + st0 * (spB * vz);
                var z2:Number = ct1 * pz + st1 * (spB * vz);
                var z3b:Number = ct1 * pz + st1 * (spA * vz);
                if (z0 > -0.02 && z1 > -0.02 && z2 > -0.02 && z3b > -0.02) {
                    var q:Array = [
                        [cx + R * (ct0 * px + st0 * (cpA * ux + spA * vx)), cy + R * (ct0 * py + st0 * (cpA * uy + spA * vy))],
                        [cx + R * (ct0 * px + st0 * (cpB * ux + spB * vx)), cy + R * (ct0 * py + st0 * (cpB * uy + spB * vy))],
                        [cx + R * (ct1 * px + st1 * (cpB * ux + spB * vx)), cy + R * (ct1 * py + st1 * (cpB * uy + spB * vy))],
                        [cx + R * (ct1 * px + st1 * (cpA * ux + spA * vx)), cy + R * (ct1 * py + st1 * (cpA * uy + spA * vy))]
                    ];
                    fillClippedPoly(mc, q, 0xFFFFFF);
                }
            }
        }
    }

    private static function drawClippedRibbon(mc:MovieClip, pts:Array, halfT:Number):Void {
        var n:Number = pts.length;
        if (n < 2) return;
        var i:Number;
        for (i = 0; i < n - 1; i++) {
            var x0:Number = pts[i][0];
            var y0:Number = pts[i][1];
            var x1:Number = pts[i + 1][0];
            var y1:Number = pts[i + 1][1];
            // Quick reject completely outside [2..98]
            if ((x0 < 2 && x1 < 2) || (x0 > 98 && x1 > 98) || (y0 < 2 && y1 < 2) || (y0 > 98 && y1 > 98)) continue;
            var dx:Number = x1 - x0;
            var dy:Number = y1 - y0;
            var l:Number = Math.sqrt(dx * dx + dy * dy);
            if (l < 0.01) continue;
            var ex:Number = (dx / l) * 0.28;
            var ey:Number = (dy / l) * 0.28;
            var nx:Number = (-dy / l) * halfT;
            var ny:Number = (dx / l) * halfT;
            var q:Array = [
                [x0 - ex + nx, y0 - ey + ny],
                [x1 + ex + nx, y1 + ey + ny],
                [x1 + ex - nx, y1 + ey - ny],
                [x0 - ex - nx, y0 - ey - ny]
            ];
            fillClippedPoly(mc, q, 0xFFFFFF);
        }
    }

    private static function clipPolyEdge(poly:Array, edge:Number, val:Number):Array {
        var res:Array = [];
        var n:Number = poly.length;
        if (n == 0) return res;
        var s:Array = poly[n - 1];
        var i:Number;
        for (i = 0; i < n; i++) {
            var e:Array = poly[i];
            var ein:Boolean = (edge == 0) ? (e[0] >= val) : ((edge == 1) ? (e[0] <= val) : ((edge == 2) ? (e[1] >= val) : (e[1] <= val)));
            var sin:Boolean = (edge == 0) ? (s[0] >= val) : ((edge == 1) ? (s[0] <= val) : ((edge == 2) ? (s[1] >= val) : (s[1] <= val)));
            if (ein) {
                if (!sin) {
                    var t1:Number = (edge < 2) ? ((val - s[0]) / (e[0] - s[0])) : ((val - s[1]) / (e[1] - s[1]));
                    res.push([s[0] + t1 * (e[0] - s[0]), s[1] + t1 * (e[1] - s[1])]);
                }
                res.push(e);
            } else if (sin) {
                var t2:Number = (edge < 2) ? ((val - s[0]) / (e[0] - s[0])) : ((val - s[1]) / (e[1] - s[1]));
                res.push([s[0] + t2 * (e[0] - s[0]), s[1] + t2 * (e[1] - s[1])]);
            }
            s = e;
        }
        return res;
    }

    private static function fillClippedPoly(mc:MovieClip, poly:Array, col:Number):Void {
        var p:Array = clipPolyEdge(poly, 0, 4.0);
        if (p.length < 3) return;
        p = clipPolyEdge(p, 1, 96.0);
        if (p.length < 3) return;
        p = clipPolyEdge(p, 2, 4.0);
        if (p.length < 3) return;
        p = clipPolyEdge(p, 3, 96.0);
        if (p.length < 3) return;
        drawPoly(mc, p, col);
    }

    private static function drawBadgeText(container:MovieClip, x:Number, y:Number, size:Number,
                                          label:String, col:Number, basePt:Number):Void {
        var pt:Number = Math.round(basePt * (size / 100.0));
        if (pt < 12) pt = 12;
        var ty:Number = y + Math.round((size - pt * 1.35) / 2);
        var tf:TextField = container.createTextField("logoTxt", 3, x + 2, ty, size - 4, Math.round(pt * 1.5));
        tf.embedFonts = true;
        tf.selectable = false;
        var fmt:TextFormat = new TextFormat();
        fmt.font = "ArialBold";
        fmt.size = pt;
        fmt.color = col;
        fmt.align = "center";
        fmt.bold = true;
        tf.setNewTextFormat(fmt);
        tf.text = label;
    }

    private static function drawHeart(mc:MovieClip, cx:Number, cy:Number, r:Number, col:Number):Void {
        mc.beginFill(col, 100);
        mc.moveTo(cx, cy - r * 0.55);
        mc.curveTo(cx - r * 0.42, cy - r * 1.02, cx - r * 0.85, cy - r * 0.66);
        mc.curveTo(cx - r * 1.12, cy - r * 0.35, cx - r * 0.88, cy + r * 0.02);
        mc.lineTo(cx, cy + r * 0.92);
        mc.lineTo(cx + r * 0.88, cy + r * 0.02);
        mc.curveTo(cx + r * 1.12, cy - r * 0.35, cx + r * 0.85, cy - r * 0.66);
        mc.curveTo(cx + r * 0.42, cy - r * 1.02, cx, cy - r * 0.55);
        mc.endFill();
    }

    private static function drawRoundedRectFill(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, r:Number, col:Number):Void {
        mc.beginFill(col, 100);
        mc.moveTo(x + r, y);
        mc.lineTo(x + w - r, y);
        mc.curveTo(x + w, y, x + w, y + r);
        mc.lineTo(x + w, y + h - r);
        mc.curveTo(x + w, y + h, x + w - r, y + h);
        mc.lineTo(x + r, y + h);
        mc.curveTo(x, y + h, x, y + h - r);
        mc.lineTo(x, y + r);
        mc.curveTo(x, y, x + r, y);
        mc.endFill();
    }

    private static function drawRoundedRectStroke(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, r:Number, thick:Number, col:Number):Void {
        mc.lineStyle(thick, col, 100);
        mc.moveTo(x + r, y);
        mc.lineTo(x + w - r, y);
        mc.curveTo(x + w, y, x + w, y + r);
        mc.lineTo(x + w, y + h - r);
        mc.curveTo(x + w, y + h, x + w - r, y + h);
        mc.lineTo(x + r, y + h);
        mc.curveTo(x, y + h, x, y + h - r);
        mc.lineTo(x, y + r);
        mc.curveTo(x, y, x + r, y);
    }

    private static function drawRect(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, col:Number):Void {
        mc.beginFill(col, 100);
        mc.moveTo(x, y); mc.lineTo(x + w, y); mc.lineTo(x + w, y + h); mc.lineTo(x, y + h); mc.lineTo(x, y);
        mc.endFill();
    }

    private static function drawPoly(mc:MovieClip, pts:Array, col:Number):Void {
        mc.beginFill(col, 100);
        mc.moveTo(pts[0][0], pts[0][1]);
        var i:Number;
        for (i = 1; i < pts.length; i++) mc.lineTo(pts[i][0], pts[i][1]);
        mc.lineTo(pts[0][0], pts[0][1]);
        mc.endFill();
    }

    private static function drawCircleFill(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number, segs:Number, col:Number):Void {
        mc.beginFill(col, 100);
        mc.moveTo(cx + rx, cy);
        var i:Number;
        for (i = 1; i <= segs; i++) {
            var a:Number = (i / segs) * Math.PI * 2;
            mc.lineTo(cx + Math.cos(a) * rx, cy + Math.sin(a) * ry);
        }
        mc.endFill();
    }

    private static function drawCircleStroke(mc:MovieClip, cx:Number, cy:Number, r:Number, segs:Number, thick:Number, col:Number):Void {
        drawEllipseStroke(mc, cx, cy, r, r, segs, thick, col);
    }

    private static function drawEllipseStroke(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number, segs:Number, thick:Number, col:Number):Void {
        mc.lineStyle(thick, col, 100);
        mc.moveTo(cx + rx, cy);
        var i:Number;
        for (i = 1; i <= segs; i++) {
            var a:Number = (i / segs) * Math.PI * 2;
            mc.lineTo(cx + Math.cos(a) * rx, cy + Math.sin(a) * ry);
        }
    }
}
