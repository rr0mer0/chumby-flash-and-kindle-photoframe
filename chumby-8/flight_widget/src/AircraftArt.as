class AircraftArt {
    // Reusable architectural side-profile aircraft renderer (poster print style, facing RIGHT)
    // Strictly separates fillMc (beginFill only) and lineMc (lineStyle only) for flawless Flash Lite rendering.

    public static function draw(container:MovieClip, cx:Number, cy:Number, scale:Number, ac:Object):Void {
        var fillMc:MovieClip = container.createEmptyMovieClip("artFill", 1);
        var lineMc:MovieClip = container.createEmptyMovieClip("artLine", 2);
        var tfTitle:TextField = container.createTextField("artTitle", 3, 0, 0, 10, 10);
        tfTitle._visible = false;

        fillMc._x = cx;
        fillMc._y = cy;
        fillMc._xscale = scale * 100;
        fillMc._yscale = scale * 100;

        lineMc._x = cx;
        lineMc._y = cy;
        lineMc._xscale = scale * 100;
        lineMc._yscale = scale * 100;

        if (ac == null) {
            // Subtle idle airliner silhouette
            drawJet(fillMc, lineMc, container, cx, cy, scale, "B738", "A3", {
                key:"IDLE", body:0xE6EDF5, belly:0xCFD9E6, tail:0x96AEC8, accent:0xB4C8DE,
                eng:0xB0C2D6, title:"", titleCol:0x5A6E85, mask:false
            });
            return;
        }

        var cs:String = (ac.cs != undefined) ? String(ac.cs).toUpperCase() : "";
        var al:String = (ac.airline != undefined) ? String(ac.airline).toUpperCase() : "";
        var tp:String = (ac.type != undefined) ? String(ac.type).toUpperCase() : "";
        var ct:String = (ac.cat != undefined) ? String(ac.cat).toUpperCase() : "";
        var heli:Boolean = (ac.heli === true || ac.heli == "1");
        var med:Boolean = (ac.med === true || ac.med == "1");
        var liv:Object = getLivery(cs, al, med);

        if (heli) {
            drawHelicopter(fillMc, lineMc, liv);
            return;
        }

        var isProp:Boolean = (ct == "A1" ||
            tp.indexOf("C15") == 0 || tp.indexOf("C17") == 0 || tp.indexOf("C18") == 0 ||
            tp.indexOf("C20") == 0 || tp.indexOf("C21") == 0 || tp.indexOf("SR2") == 0 ||
            tp.indexOf("PA2") == 0 || tp.indexOf("PA3") == 0 || tp.indexOf("PA4") == 0 ||
            tp.indexOf("BE3") == 0 || tp.indexOf("BE5") == 0 || tp.indexOf("BE2") == 0 ||
            tp.indexOf("PC1") == 0 || tp.indexOf("TBM") == 0 || tp.indexOf("DA4") == 0 ||
            tp.indexOf("M20") == 0 || tp.indexOf("RV") == 0 || tp.indexOf("L8") == 0);
        if (isProp) {
            drawPropPlane(fillMc, lineMc, liv);
            return;
        }

        drawJet(fillMc, lineMc, container, cx, cy, scale, tp, ct, liv);
    }

    private static function getLivery(cs:String, al:String, med:Boolean):Object {
        if (med) {
            return {key:"MED", body:0xFFFFFF, belly:0xFFFFFF, tail:0xD2232D, accent:0xF23842, eng:0xD2232D, title:"MEDEVAC", titleCol:0xC81E28, mask:false};
        }
        if (cs.indexOf("UAL") == 0 || al.indexOf("UNITED") >= 0) {
            return {key:"UAL", body:0xFFFFFF, belly:0xD6DEE8, tail:0x0F3B82, accent:0x3C92E6, eng:0x0F3B82, title:"UNITED", titleCol:0x143D82, mask:false};
        }
        if (cs.indexOf("SWA") == 0 || al.indexOf("SOUTHWEST") >= 0) {
            return {key:"SWA", body:0x224EB8, belly:0x1A3E96, tail:0x224EB8, accent:0xE63338, accent2:0xF8BD24, eng:0x224EB8, title:"Southwest", titleCol:0xFFFFFF, mask:false};
        }
        if (cs.indexOf("AAL") == 0 || al.indexOf("AMERICAN") >= 0) {
            return {key:"AAL", body:0xE6E9EE, belly:0xD2D7DF, tail:0x1450A3, accent:0xD62832, eng:0xD6DBE2, title:"American", titleCol:0x2A3646, mask:false};
        }
        if (cs.indexOf("DAL") == 0 || al.indexOf("DELTA") >= 0) {
            return {key:"DAL", body:0xFFFFFF, belly:0x13224C, tail:0x13224C, accent:0xC81D32, accent2:0xE62E42, eng:0x13224C, title:"DELTA", titleCol:0x13224C, mask:false};
        }
        if (cs.indexOf("FFT") == 0 || al.indexOf("FRONTIER") >= 0) {
            return {key:"FFT", body:0xFFFFFF, belly:0xF0F4F2, tail:0x157A42, accent:0x6CC24A, eng:0x157A42, title:"FRONTIER", titleCol:0x157A42, mask:false};
        }
        if (cs.indexOf("ASA") == 0 || al.indexOf("ALASKA") >= 0) {
            return {key:"ASA", body:0xFFFFFF, belly:0xF2F5F8, tail:0x123264, accent:0x2AB8B8, accent2:0x82D246, eng:0x123264, title:"Alaska", titleCol:0x123264, mask:false};
        }
        if (cs.indexOf("NKS") == 0 || al.indexOf("SPIRIT") >= 0) {
            return {key:"NKS", body:0xFCD614, belly:0xF0C80E, tail:0xFCD614, accent:0x181818, eng:0xFCD614, title:"spirit", titleCol:0x141414, mask:false};
        }
        if (cs.indexOf("JBU") == 0 || al.indexOf("JETBLUE") >= 0) {
            return {key:"JBU", body:0xFFFFFF, belly:0x143366, tail:0x143366, accent:0x3296E6, accent2:0x5EC4B8, eng:0x143366, title:"jetBlue", titleCol:0x143366, mask:false};
        }
        if (cs.indexOf("FDX") == 0 || al.indexOf("FEDEX") >= 0) {
            return {key:"FDX", body:0xFFFFFF, belly:0xECEFF4, tail:0x4D148C, accent:0xFF6600, eng:0xDCDFE6, title:"FedEx", titleCol:0x4D148C, mask:false};
        }
        if (cs.indexOf("UPS") == 0 || al.indexOf("UPS") >= 0) {
            return {key:"UPS", body:0xFFFFFF, belly:0x422414, tail:0x422414, accent:0xF4B81E, eng:0x422414, title:"UPS", titleCol:0x422414, mask:false};
        }
        if (cs.indexOf("ACA") == 0 || al.indexOf("AIR CANADA") >= 0) {
            return {key:"ACA", body:0xFFFFFF, belly:0x16181C, tail:0x16181C, accent:0xDC242C, eng:0x16181C, title:"AIR CANADA", titleCol:0x181C20, mask:true};
        }
        if (cs.indexOf("DLH") == 0 || al.indexOf("LUFTHANSA") >= 0) {
            return {key:"DLH", body:0xFFFFFF, belly:0xF0F3F7, tail:0x0E224C, accent:0xF2B824, eng:0xFFFFFF, title:"Lufthansa", titleCol:0x0E224C, mask:false};
        }
        if (cs.indexOf("BAW") == 0 || al.indexOf("BRITISH") >= 0) {
            return {key:"BAW", body:0xFFFFFF, belly:0x1A2E66, tail:0x1A2E66, accent:0xD62432, eng:0x1A2E66, title:"BRITISH AIRWAYS", titleCol:0x1A2E66, mask:false};
        }
        if (cs.indexOf("ATN") == 0 || cs.indexOf("ABX") == 0 || al.indexOf("PRIME") >= 0) {
            return {key:"AMZ", body:0x30A4E0, belly:0x1E2630, tail:0x232B35, accent:0xFFFFFF, eng:0x30A4E0, title:"Prime Air", titleCol:0xFFFFFF, mask:false};
        }
        if (cs.indexOf("SKW") == 0 || al.indexOf("SKYWEST") >= 0) {
            return {key:"SKW", body:0xFFFFFF, belly:0xDCE4EE, tail:0x164A94, accent:0x4EA0E8, eng:0x164A94, title:"SKYWEST", titleCol:0x164A94, mask:false};
        }
        if (cs.indexOf("AAY") == 0 || al.indexOf("ALLEGIANT") >= 0) {
            return {key:"AAY", body:0xFFFFFF, belly:0xE8EEF4, tail:0x1656A6, accent:0xF69620, accent2:0xFCD026, eng:0x1656A6, title:"allegiant", titleCol:0x1656A6, mask:false};
        }
        if (cs.indexOf("SCX") == 0 || al.indexOf("SUN COUNTRY") >= 0) {
            return {key:"SCX", body:0xFFFFFF, belly:0xECEFF4, tail:0x18346C, accent:0xF28422, eng:0x18346C, title:"sun country", titleCol:0x18346C, mask:false};
        }
        return {key:"GEN", body:0xF8FAFC, belly:0xDCE3EC, tail:0x25569A, accent:0x5A96DC, eng:0xD2DAE4, title:"", titleCol:0x254060, mask:false};
    }

    private static function drawJet(fillMc:MovieClip, lineMc:MovieClip, container:MovieClip,
                                    cx:Number, cy:Number, scale:Number, tp:String, ct:String, liv:Object):Void {
        var isWide:Boolean = (ct == "A5" ||
            tp.indexOf("B77") == 0 || tp.indexOf("B78") == 0 || tp.indexOf("B76") == 0 ||
            tp.indexOf("B74") == 0 || tp.indexOf("A33") == 0 || tp.indexOf("A34") == 0 ||
            tp.indexOf("A35") == 0 || tp.indexOf("A38") == 0 || tp.indexOf("MD11") == 0);
        var isA350:Boolean = (tp.indexOf("A35") == 0);
        var isAirbus:Boolean = (tp.indexOf("A3") == 0 || tp.indexOf("A22") == 0);
        var isCrj:Boolean = (tp.indexOf("CRJ") == 0 || tp.indexOf("E14") == 0 || tp.indexOf("E13") == 0 || tp.indexOf("MD8") == 0 || tp.indexOf("B71") == 0);

        var L:Number = isWide ? 286 : (isCrj ? 225 : 254); // Half-length in local coords
        var H:Number = isWide ? 22 : (isCrj ? 16 : 19);    // Half-height of fuselage tube
        var tailTopY:Number = isWide ? -102 : (isCrj ? -80 : -92);
        var outCol:Number = 0x20262E;

        // 1. VERTICAL TAIL FIN (left side, swept forward toward nose)
        var tBaseL:Number = -L + 36;
        var tBaseR:Number = -L + (isWide ? 114 : 102);
        var tTipL:Number = -L + 2;
        var tTipR:Number = -L + (isWide ? 28 : 24);

        var tailPoly:Array = [
            [tBaseL, -H + 8], [tTipL, tailTopY], [tTipR, tailTopY], [tBaseR, -H + 1]
        ];
        drawPoly(fillMc, tailPoly, liv.tail);

        // Airline-specific tail art (poster fidelity!)
        if (liv.key == "SWA") {
            // Sweeping yellow + red diagonal bands on Southwest tail
            drawPoly(fillMc, [[tTipL, tailTopY], [tTipL + 10, tailTopY], [tBaseL + 42, -H + 6], [tBaseL + 22, -H + 8]], 0xF8BD24);
            drawPoly(fillMc, [[tTipL + 10, tailTopY], [tTipR, tailTopY], [tBaseL + 66, -H + 3], [tBaseL + 42, -H + 6]], 0xE63338);
            drawPoly(fillMc, [[tBaseL + 64, -H + 3], [tBaseR, -H + 1], [tBaseR + 24, H - 1], [tBaseL + 42, H - 1]], 0xF8BD24);
            drawPoly(fillMc, [[tBaseL + 24, -H + 7], [tBaseL + 64, -H + 3], [tBaseL + 42, H - 1], [tBaseL + 8, H - 2]], 0xE63338);
        } else if (liv.key == "AAL") {
            // Red/white/blue horizontal flag bars on American tail
            var ty:Number;
            var stripeIdx:Number = 0;
            for (ty = tailTopY + 6; ty < -H - 2; ty += 11) {
                var frac:Number = (ty - tailTopY) / (-H + 4 - tailTopY);
                var sx0:Number = tTipL + (tBaseL - tTipL) * frac;
                var sx1:Number = tTipR + (tBaseR - tTipR) * frac;
                var sCol:Number = (stripeIdx < 3) ? ((stripeIdx % 2 == 0) ? 0x1652A8 : 0xF4F7FA) : ((stripeIdx % 2 == 0) ? 0xD62832 : 0xF4F7FA);
                drawPoly(fillMc, [[sx0, ty], [sx1, ty], [sx1 + 4, ty + 8], [sx0 + 3, ty + 8]], sCol);
                stripeIdx++;
            }
        } else if (liv.key == "DAL") {
            // Two-tone crimson Delta widget triangle
            var mx:Number = (tTipL + tBaseR) * 0.5 - 4;
            var my:Number = (tailTopY - H) * 0.5;
            drawPoly(fillMc, [[mx - 4, my - 24], [mx - 22, my + 24], [mx - 4, my + 12]], 0x9E1426);
            drawPoly(fillMc, [[mx - 4, my - 24], [mx + 18, my + 24], [mx - 4, my + 12]], 0xE6263A);
            drawPoly(fillMc, [[mx - 4, my + 15], [mx - 20, my + 26], [mx + 16, my + 26]], 0xC81C30);
        } else if (liv.key == "UAL") {
            // Evo Blue globe arcs on United tail
            var gcx:Number = (tBaseL + tBaseR) * 0.5 - 10;
            var gcy:Number = -H - 24;
            drawCircleFill(fillMc, gcx, gcy, 22, 22, 20, 0x2674CC);
            drawCircleStroke(lineMc, gcx, gcy, 22, 20, 1.2, 0x82C8FF);
            drawCircleStroke(lineMc, gcx, gcy, 12, 16, 1.0, 0x9ED6FF);
            lineMc.lineStyle(1, 0x9ED6FF, 100);
            lineMc.moveTo(gcx - 20, gcy - 8); lineMc.lineTo(gcx + 20, gcy - 8);
            lineMc.moveTo(gcx - 22, gcy);     lineMc.lineTo(gcx + 22, gcy);
            lineMc.moveTo(gcx - 20, gcy + 8); lineMc.lineTo(gcx + 20, gcy + 8);
        } else if (liv.key == "FFT") {
            // Green tail with lime accent stripe
            drawPoly(fillMc, [[tBaseL + 6, -H + 4], [tTipL + 10, tailTopY + 24], [tTipR + 10, tailTopY + 34], [tBaseR - 6, -H + 1]], 0x6CC24A);
        } else if (liv.key == "ASA") {
            // Alaska navy/teal/lime flowing ribbon
            drawPoly(fillMc, [[tBaseL + 12, -H + 4], [tTipR + 2, tailTopY + 22], [tBaseR, -H + 1], [tBaseR - 22, -H + 1]], 0x2AB8B8);
            drawPoly(fillMc, [[tBaseL + 28, -H + 3], [tTipR + 10, tailTopY + 38], [tBaseR, -H + 1], [tBaseR - 10, -H + 1]], 0x82D246);
        } else if (liv.key == "JBU") {
            // Geometric blue/teal tail blocks
            drawPoly(fillMc, [[tTipL + 5, tailTopY + 14], [tTipR + 4, tailTopY + 14], [tBaseL + 28, -H - 18], [tBaseL + 14, -H - 18]], 0x3296E6);
            drawPoly(fillMc, [[tBaseL + 16, -H - 18], [tBaseR - 10, -H - 18], [tBaseR - 4, -H + 1], [tBaseL + 10, -H + 1]], 0x5EC4B8);
        } else if (liv.key == "FDX") {
            // Sweeping purple aft fuselage wedge
            drawPoly(fillMc, [[tBaseL, -H + 8], [tBaseR, -H + 1], [tBaseR + 26, H], [tBaseL + 4, H - 2]], 0x4D148C);
        } else if (liv.key == "ACA") {
            // Red maple leaf circle on black tail
            var acx:Number = (tTipL + tBaseR) * 0.5 - 6;
            var acy:Number = (tailTopY - H) * 0.5 + 4;
            drawCircleFill(fillMc, acx, acy, 16, 16, 18, 0xDC242C);
        } else if (liv.key == "DLH") {
            // Yellow/white crane medallion on navy tail
            var lcx:Number = (tTipL + tBaseR) * 0.5 - 6;
            var lcy:Number = (tailTopY - H) * 0.5 + 2;
            drawCircleStroke(lineMc, lcx, lcy, 15, 18, 1.5, 0xFFFFFF);
            lineMc.lineStyle(2, 0xFFFFFF, 100);
            lineMc.moveTo(lcx - 9, lcy + 3); lineMc.lineTo(lcx + 9, lcy - 3);
        } else if (liv.key == "MED") {
            var mcx:Number = (tTipL + tBaseR) * 0.5 - 4;
            var mcy:Number = (tailTopY - H) * 0.5 + 4;
            drawRect(fillMc, mcx - 5, mcy - 14, 10, 28, 0xFFFFFF);
            drawRect(fillMc, mcx - 14, mcy - 5, 28, 10, 0xFFFFFF);
        } else if (liv.key != "NKS" && liv.key != "UPS" && liv.key != "AMZ") {
            drawPoly(fillMc, [[tTipL + 8, tailTopY], [tTipR, tailTopY], [tBaseR, -H + 1], [tBaseR - 18, -H + 1]], liv.accent);
        }

        // Tail outline
        strokePoly(lineMc, tailPoly, 1.8, outCol);

        // 2. MAIN FUSELAGE TUBE (facing RIGHT, smooth tapered tail + aerodynamic nose cone!)
        var noseCurveX:Number = L - (isAirbus ? 44 : 52);
        var noseTipY:Number = isAirbus ? 3 : 5;
        var fuseTopY:Number = -H;
        var fuseBotY:Number = H;

        // Fill fuselage
        fillMc.beginFill(liv.body, 100);
        fillMc.moveTo(-L, -6);
        fillMc.lineTo(-L + 62, fuseTopY);
        fillMc.lineTo(noseCurveX, fuseTopY);
        fillMc.curveTo(L - 12, fuseTopY, L, noseTipY);
        fillMc.curveTo(L - 8, fuseBotY, noseCurveX - 8, fuseBotY);
        fillMc.lineTo(-L + 108, fuseBotY);
        fillMc.curveTo(-L + 42, fuseBotY - 2, -L, 2);
        fillMc.lineTo(-L, -6);
        fillMc.endFill();

        // Belly shading / airline belly stripe
        if (liv.belly != liv.body) {
            fillMc.beginFill(liv.belly, 100);
            fillMc.moveTo(-L + 58, fuseBotY - 6);
            fillMc.lineTo(noseCurveX - 2, fuseBotY - 6);
            fillMc.curveTo(L - 18, fuseBotY - 2, noseCurveX - 8, fuseBotY);
            fillMc.lineTo(-L + 108, fuseBotY);
            fillMc.lineTo(-L + 58, fuseBotY - 6);
            fillMc.endFill();
        }
        // Subtle light-blue United cheatline or UPS gold cheatline
        if (liv.key == "UAL") {
            drawRect(fillMc, -L + 68, fuseBotY - 8, L * 1.68, 2.5, 0x3C92E6);
        } else if (liv.key == "UPS") {
            drawRect(fillMc, -L + 68, fuseBotY - 8, L * 1.68, 2.5, 0xF4B81E);
        } else if (liv.key == "SWA") {
            // Forward-swept aft belly red/yellow wave
            drawPoly(fillMc, [[-L + 40, -6], [-L + 78, fuseTopY], [-L + 104, fuseBotY], [-L + 60, fuseBotY - 4]], 0xE63338);
            drawPoly(fillMc, [[-L + 78, fuseTopY], [-L + 94, fuseTopY], [-L + 122, fuseBotY], [-L + 104, fuseBotY]], 0xF8BD24);
        } else if (liv.key == "FDX") {
            drawPoly(fillMc, [[-L + 12, -4], [-L + 72, fuseTopY], [-L + 114, fuseBotY], [-L + 58, fuseBotY - 4]], 0x4D148C);
        }

        // Crisp fuselage architectural outline
        lineMc.lineStyle(1.8, outCol, 100);
        lineMc.moveTo(-L, -6);
        lineMc.lineTo(-L + 62, fuseTopY);
        lineMc.lineTo(noseCurveX, fuseTopY);
        lineMc.curveTo(L - 12, fuseTopY, L, noseTipY);
        lineMc.curveTo(L - 8, fuseBotY, noseCurveX - 8, fuseBotY);
        lineMc.lineTo(-L + 108, fuseBotY);
        lineMc.curveTo(-L + 42, fuseBotY - 2, -L, 2);
        lineMc.lineTo(-L, -6);

        // 3. COCKPIT WINDSHIELD (with A350/Air Canada raccoon mask!)
        var ckX:Number = L - 34;
        var ckY:Number = fuseTopY + 5;
        if (isA350 || liv.mask) {
            drawPoly(fillMc, [[ckX - 2, ckY + 7], [ckX + 5, ckY], [ckX + 20, ckY + 2], [ckX + 24, ckY + 8], [ckX - 2, ckY + 8]], 0x161A20);
        }
        drawPoly(fillMc, [[ckX, ckY + 6], [ckX + 6, ckY + 1], [ckX + 18, ckY + 2], [ckX + 21, ckY + 7]], 0x26384E);
        strokePoly(lineMc, [[ckX, ckY + 6], [ckX + 6, ckY + 1], [ckX + 18, ckY + 2], [ckX + 21, ckY + 7]], 1.2, outCol);

        // 4. PASSENGER DOORS & CABIN WINDOW ROW (authentic poster dots + doors!)
        var doorPositions:Array = isWide ? [-L + 112, -10, 96, L - 56] : [-L + 104, L - 52];
        var dIdx:Number;
        for (dIdx = 0; dIdx < doorPositions.length; dIdx++) {
            var dx:Number = doorPositions[dIdx];
            drawRect(fillMc, dx, -8, 9, 17, liv.body);
            lineMc.lineStyle(1.2, 0x4A5462, 100);
            lineMc.moveTo(dx, -8); lineMc.lineTo(dx + 9, -8);
            lineMc.lineTo(dx + 9, 9); lineMc.lineTo(dx, 9); lineMc.lineTo(dx, -8);
        }

        // Tiny crisp passenger window dots (skip freighters FedEx/UPS/Amazon)
        var isCargo:Boolean = (liv.key == "FDX" || liv.key == "UPS" || liv.key == "AMZ");
        if (!isCargo) {
            var wx:Number;
            var wStart:Number = -L + 124;
            var wEnd:Number = L - 64;
            var wStep:Number = isWide ? 6.5 : 7.0;
            for (wx = wStart; wx < wEnd; wx += wStep) {
                var nearDoor:Boolean = false;
                for (dIdx = 0; dIdx < doorPositions.length; dIdx++) {
                    if (wx >= doorPositions[dIdx] - 3 && wx <= doorPositions[dIdx] + 12) {
                        nearDoor = true;
                        break;
                    }
                }
                if (!nearDoor) {
                    drawRect(fillMc, wx, -3, 3.2, 4.2, 0x263240);
                }
            }
        }

        // 5. HORIZONTAL STABILIZER (tucked cleanly at tail)
        var hStab:Array = [[-L + 4, -2], [-L + 34, -4], [-L + 48, 2], [-L + 14, 4]];
        drawPoly(fillMc, hStab, 0xE2E7EE);
        strokePoly(lineMc, hStab, 1.4, outCol);

        // 6. WING + UPWARD SHARKLET / WINGLET + DETAILED TURBOFAN ENGINE
        if (isCrj) {
            // Rear fuselage mounted engine for CRJ / ERJ-145
            var reX:Number = -L + 72;
            drawRect(fillMc, reX, -14, 40, 14, liv.eng);
            drawRect(fillMc, reX + 34, -14, 6, 14, 0xC8D0DC);
            lineMc.lineStyle(1.5, outCol, 100);
            lineMc.moveTo(reX, -14); lineMc.lineTo(reX + 40, -14);
            lineMc.lineTo(reX + 40, 0); lineMc.lineTo(reX, 0); lineMc.lineTo(reX, -14);
            // Clean mid wing
            var cw:Array = [[-46, 6], [28, 12], [44, 18], [-32, 16]];
            drawPoly(fillMc, cw, 0xDCE2EA);
            strokePoly(lineMc, cw, 1.5, outCol);
        } else {
            // Swept winglet sticking cleanly above wing mid-section (signature detail from the posters!)
            var wlX:Number = isWide ? -62 : -52;
            var winglet:Array = [
                [wlX - 10, -H - 18], [wlX - 2, -H - 18], [wlX + 12, 4], [wlX + 2, 4]
            ];
            drawPoly(fillMc, winglet, (liv.key == "SWA" || liv.key == "AAL" || liv.key == "FFT" || liv.key == "DAL" || liv.key == "UAL") ? liv.tail : 0xD2DAE4);
            strokePoly(lineMc, winglet, 1.4, outCol);

            // Sleek horizontal side-elevation wing fairing + swept wing profile
            var wingPoly:Array = [
                [wlX + 2, 4], [isWide ? 42 : 34, 14], [isWide ? 24 : 18, 22], [wlX + 14, 12]
            ];
            drawPoly(fillMc, wingPoly, 0xE6EBF2);
            strokePoly(lineMc, wingPoly, 1.5, outCol);

            // High-bypass underwing turbofan nacelle + metallic silver intake lip + exhaust cone
            var engX:Number = isWide ? 14 : 10;
            var engY:Number = H - 5;
            var engW:Number = isWide ? 56 : 46;
            var engH:Number = isWide ? 24 : 20;
            // Exhaust cone (left)
            drawPoly(fillMc, [[engX - 12, engY + 4], [engX, engY + 2], [engX, engY + engH - 2], [engX - 12, engY + engH - 5]], 0x7A8492);
            strokePoly(lineMc, [[engX - 12, engY + 4], [engX, engY + 2], [engX, engY + engH - 2], [engX - 12, engY + engH - 5]], 1.2, outCol);
            // Main cowling
            drawRect(fillMc, engX, engY, engW, engH, liv.eng);
            // Metallic silver intake lip (right edge)
            drawRect(fillMc, engX + engW - 7, engY, 7, engH, 0xD0D8E2);
            // Engine outline
            lineMc.lineStyle(1.6, outCol, 100);
            lineMc.moveTo(engX, engY);
            lineMc.lineTo(engX + engW, engY);
            lineMc.lineTo(engX + engW, engY + engH);
            lineMc.lineTo(engX, engY + engH);
            lineMc.lineTo(engX, engY);
            lineMc.moveTo(engX + engW - 7, engY);
            lineMc.lineTo(engX + engW - 7, engY + engH);
        }

        // 7. FUSELAGE AIRLINE TITLES (crisp embedded ArialBold positioned above forward windows!)
        if (liv.title != undefined && liv.title.length > 0 && scale >= 0.65) {
            var fontSize:Number = Math.round((isWide ? 13 : 12) * scale);
            if (fontSize < 9) fontSize = 9;
            var txPos:Number = cx + Math.round((L - 178) * scale);
            var tyPos:Number = cy + Math.round((fuseTopY + 1) * scale);
            var twBox:Number = Math.round(126 * scale);
            var thBox:Number = Math.round(20 * scale);
            var tf:TextField = container.createTextField("artTitle", 3, txPos, tyPos, twBox, thBox);
            tf.embedFonts = true;
            tf.selectable = false;
            var fmt:TextFormat = new TextFormat();
            fmt.font = "ArialBold";
            fmt.size = fontSize;
            fmt.color = liv.titleCol;
            fmt.align = "right";
            fmt.bold = true;
            tf.setNewTextFormat(fmt);
            tf.text = liv.title;
        }
    }

    private static function drawPropPlane(fillMc:MovieClip, lineMc:MovieClip, liv:Object):Void {
        // Architectural side-profile Cessna / Cirrus / GA prop facing RIGHT
        var outCol:Number = 0x20262E;
        // Tail fin (left)
        var tailP:Array = [[-160, -8], [-174, -68], [-152, -68], [-112, -12]];
        drawPoly(fillMc, tailP, liv.tail);
        strokePoly(lineMc, tailP, 1.8, outCol);

        // Cabin & fuselage
        var bodyP:Array = [
            [-162, -10], [-14, -36], [68, -36], [110, -18], [164, -14],
            [164, 14], [108, 22], [-18, 22], [-162, 6]
        ];
        drawPoly(fillMc, bodyP, 0xF8FAFC);
        // Accent cheatline stripe
        drawPoly(fillMc, [[-158, -1], [162, 2], [162, 9], [-158, 4]], liv.tail);
        strokePoly(lineMc, bodyP, 1.8, outCol);

        // High wing + strut
        drawRect(fillMc, -24, -44, 96, 10, 0xDCE3EC);
        lineMc.lineStyle(1.6, outCol, 100);
        lineMc.moveTo(-24, -44); lineMc.lineTo(72, -44); lineMc.lineTo(72, -34); lineMc.lineTo(-24, -34); lineMc.lineTo(-24, -44);
        lineMc.moveTo(28, -34); lineMc.lineTo(12, 20);

        // Cabin windshield & side windows
        var winP:Array = [[12, -31], [62, -31], [94, -17], [12, -16]];
        drawPoly(fillMc, winP, 0x2A3B50);
        strokePoly(lineMc, winP, 1.4, outCol);

        // Nose spinner + spinning propeller disc (right)
        var spinP:Array = [[164, -14], [190, -5], [190, 5], [164, 12]];
        drawPoly(fillMc, spinP, 0xC82830);
        strokePoly(lineMc, spinP, 1.5, outCol);
        drawRect(fillMc, 190, -60, 4, 118, 0x6A7482);

        // Fixed tricycle landing gear with wheel fairings
        lineMc.lineStyle(3, 0x46505E, 100);
        lineMc.moveTo(124, 18); lineMc.lineTo(136, 48);
        lineMc.moveTo(34, 22);  lineMc.lineTo(26, 48);
        drawCircleFill(fillMc, 136, 52, 11, 11, 14, 0x22272F);
        drawCircleFill(fillMc, 26, 52, 12, 12, 14, 0x22272F);
        drawCircleStroke(lineMc, 136, 52, 11, 14, 1.5, outCol);
        drawCircleStroke(lineMc, 26, 52, 12, 14, 1.5, outCol);
    }

    private static function drawHelicopter(fillMc:MovieClip, lineMc:MovieClip, liv:Object):Void {
        // Architectural side-profile helicopter facing RIGHT
        var outCol:Number = 0x20262E;
        // Main rotor blade & mast
        drawRect(fillMc, -168, -56, 336, 6, 0x36404C);
        drawRect(fillMc, 6, -54, 10, 20, 0x485462);
        // Tail boom & Fenestron tail fin (left)
        drawPoly(fillMc, [[-174, -8], [-42, -14], [-42, 8], [-174, 4]], liv.tail);
        drawPoly(fillMc, [[-196, -42], [-168, -42], [-156, 12], [-184, 12]], liv.tail);
        drawCircleFill(fillMc, -174, -6, 11, 11, 14, 0xFFFFFF);
        drawCircleStroke(lineMc, -174, -6, 11, 14, 1.6, outCol);
        strokePoly(lineMc, [[-174, -8], [-42, -14], [-42, 8], [-174, 4]], 1.6, outCol);
        strokePoly(lineMc, [[-196, -42], [-168, -42], [-156, 12], [-184, 12]], 1.6, outCol);
        // Main cabin pod
        drawCircleFill(fillMc, 18, 2, 86, 36, 28, liv.body);
        drawPoly(fillMc, [[-44, 12], [96, 12], [78, 32], [-28, 32]], liv.tail);
        drawCircleStroke(lineMc, 18, 2, 86, 28, 1.8, outCol);
        // Cockpit & cabin windows
        drawPoly(fillMc, [[30, -24], [82, -12], [92, 6], [30, 6]], 0x263A52);
        strokePoly(lineMc, [[30, -24], [82, -12], [92, 6], [30, 6]], 1.4, outCol);
        // Landing skids
        lineMc.lineStyle(4, 0x3E4856, 100);
        lineMc.moveTo(-26, 32); lineMc.lineTo(-34, 52);
        lineMc.moveTo(52, 32);  lineMc.lineTo(60, 52);
        lineMc.moveTo(-64, 52); lineMc.lineTo(94, 52);
        lineMc.lineTo(106, 44);
    }

    private static function drawRect(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, color:Number):Void {
        mc.beginFill(color, 100);
        mc.moveTo(x, y);
        mc.lineTo(x + w, y);
        mc.lineTo(x + w, y + h);
        mc.lineTo(x, y + h);
        mc.lineTo(x, y);
        mc.endFill();
    }

    private static function drawPoly(mc:MovieClip, pts:Array, color:Number):Void {
        mc.beginFill(color, 100);
        mc.moveTo(pts[0][0], pts[0][1]);
        var i:Number;
        for (i = 1; i < pts.length; i++) mc.lineTo(pts[i][0], pts[i][1]);
        mc.lineTo(pts[0][0], pts[0][1]);
        mc.endFill();
    }

    private static function strokePoly(mc:MovieClip, pts:Array, thick:Number, color:Number):Void {
        mc.lineStyle(thick, color, 100);
        mc.moveTo(pts[0][0], pts[0][1]);
        var i:Number;
        for (i = 1; i < pts.length; i++) mc.lineTo(pts[i][0], pts[i][1]);
        mc.lineTo(pts[0][0], pts[0][1]);
    }

    private static function drawCircleFill(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number, segs:Number, color:Number):Void {
        mc.beginFill(color, 100);
        mc.moveTo(cx + rx, cy);
        var i:Number;
        for (i = 1; i <= segs; i++) {
            var a:Number = (i / segs) * Math.PI * 2;
            mc.lineTo(cx + Math.cos(a) * rx, cy + Math.sin(a) * ry);
        }
        mc.endFill();
    }

    private static function drawCircleStroke(mc:MovieClip, cx:Number, cy:Number, r:Number, segs:Number, thick:Number, color:Number):Void {
        mc.lineStyle(thick, color, 100);
        mc.moveTo(cx + r, cy);
        var i:Number;
        for (i = 1; i <= segs; i++) {
            var a:Number = (i / segs) * Math.PI * 2;
            mc.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r);
        }
    }
}
