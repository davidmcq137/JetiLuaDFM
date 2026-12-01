/*
  svgrec.js - record what template.js draws on a canvas as SVG

  createSvgRecorder(ctx, w, h) wraps a real 2D canvas context. Every call and
  property goes to the real context, so the PNG, and everything the gauge
  code reads back (fillStyle as hex, measureText ...), is as without it. The
  drawing is also kept as SVG:

      const rec = createSvgRecorder(ctx, w, h);
      renderGauge(rec.ctx, gauge);
      const svg = rec.toSvg();       // a string, or null

  toSvg() is null if anything was drawn that this doesn't know how to write
  (rec.unsupported lists what). There is then no SVG for that panel, only the
  PNG. The recorder itself never throws into the gauge code.

  The SVG is for JAFO, which reads only this subset:
      <path>   d with absolute M L A Z (arcs: circles, 90 degrees or less),
               fill, or fill="none" with stroke and stroke-width
      <rect>   x y width height fill
      <text>   x y fill font-size font-weight text-anchor dominant-baseline
      <radialGradient>  in <defs>: cx cy r in user space, no focal point
  Colors are #rrggbb, with fill-opacity or stroke-opacity if not opaque.

  Coded by Claude Code with guidance from D. McQueeney
*/

function createSvgRecorder(real, width, height) {
    const body = [];
    const defs = [];
    const gradients = new Map();  // CanvasGradient -> {geometry, stops, id}
    const unsupported = [];

    let d = "";                   // current path
    let x0 = 0, y0 = 0;           // start of the current subpath
    let cx = 0, cy = 0;           // current point
    let clipped = false;          // a clip is in force
    const clipStack = [];         // ... as saved by save()

    function cannot(what) {
	if (!unsupported.includes(what)) {
	    unsupported.push(what);
	}
    }

    function finite(...a) {
	return a.every(Number.isFinite);
    }

    function num(v) {
	const r = Math.round(v * 1000) / 1000;
	return "" + (r == 0 ? 0 : r);  // no "-0"
    }

    function esc(s) {
	return String(s)
	    .replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g, "")
	    .replace(/&/g, "&amp;")
	    .replace(/</g, "&lt;")
	    .replace(/>/g, "&gt;")
	    .replace(/"/g, "&quot;");
    }

    // A color as a canvas context reads it back: {hex, opacity}
    function color(s) {
	if (/^#[0-9a-f]{6}$/i.test(s)) {
	    return {hex: s, opacity: 1};
	}
	const m = /^rgba\((\d+), *(\d+), *(\d+), *([\d.e-]+)\)$/.exec(s);
	if (!m) {
	    cannot("color " + s);
	    return null;
	}
	const hex = "#" + [m[1], m[2], m[3]]
	      .map((v) => Number(v).toString(16).padStart(2, "0")).join("");
	return {hex: hex, opacity: Number(m[4])};
    }

    function gradientId(g) {
	if (!g.id) {
	    // Concentric circles r0 to r1: write the stops as fractions of r1,
	    // which needs no inner radius in the SVG
	    const stops = g.stops.slice().sort((a, b) => a.offset - b.offset);
	    let s = "";
	    for (const st of stops) {
		const c = color(st.color);
		if (!c) {
		    return null;
		}
		s += '<stop offset="' + num((g.r0 + st.offset * (g.r1 - g.r0)) / g.r1) +
		    '" stop-color="' + c.hex + '"' +
		    (c.opacity < 1 ? ' stop-opacity="' + num(c.opacity) + '"' : "") + "/>";
	    }
	    g.id = "g" + defs.length;
	    defs.push('<radialGradient id="' + g.id + '" gradientUnits="userSpaceOnUse" cx="' +
		      num(g.x) + '" cy="' + num(g.y) + '" r="' + num(g.r1) + '">' +
		      s + "</radialGradient>");
	}
	return g.id;
    }

    // The attributes for painting with style as "fill" or "stroke", or null
    // if it draws nothing
    function paint(kind, style) {
	if (typeof style != "string") {
	    const g = gradients.get(style);
	    if (!g) {
		cannot("gradient");
		return null;
	    }
	    const id = gradientId(g);
	    return id ? " " + kind + '="url(#' + id + ')"' : null;
	}
	const c = color(style);
	if (!c || c.opacity == 0) {
	    return null;
	}
	return " " + kind + '="' + c.hex + '"' +
	    (c.opacity < 1 ? " " + kind + '-opacity="' + num(c.opacity) + '"' : "");
    }

    // With the value stripped nothing is drawn inside a clip today
    function emit(s) {
	if (clipped) {
	    cannot("clip");
	    return;
	}
	body.push(s);
    }

    function moveTo(x, y) {
	if (!finite(x, y)) {
	    return;
	}
	d += "M" + num(x) + " " + num(y);
	x0 = cx = x;
	y0 = cy = y;
    }

    function lineTo(x, y) {
	if (!finite(x, y)) {
	    return;
	}
	if (d == "") {
	    moveTo(x, y);
	    return;
	}
	d += "L" + num(x) + " " + num(y);
	cx = x;
	cy = y;
    }

    function arcCommand(r, sweep, x, y) {
	d += "A" + num(r) + " " + num(r) + " 0 0 " + sweep + " " + num(x) + " " + num(y);
	cx = x;
	cy = y;
    }

    function arc(x, y, r, a1, a2, ccw) {
	if (!finite(x, y, r, a1, a2)) {
	    return;
	}
	const turn = 2 * Math.PI;
	let sweep = a2 - a1;
	if (ccw) {
	    sweep = -sweep;
	}
	if (sweep >= turn) {
	    sweep = turn;
	} else {
	    sweep = ((sweep % turn) + turn) % turn;
	}
	lineTo(x + r * Math.cos(a1), y + r * Math.sin(a1));
	// Quarter circles, as Chrome's canvas makes its arcs. Not half circles:
	// there the rounding of the end points could move the center
	const n = Math.ceil(sweep / (turn / 4) - 1e-9);
	for (let i = 1; i <= n; i++) {
	    const a = a1 + (ccw ? -1 : 1) * sweep * i / n;
	    arcCommand(r, ccw ? 0 : 1, x + r * Math.cos(a), y + r * Math.sin(a));
	}
    }

    function arcTo(x1, y1, x2, y2, r) {
	if (!finite(x1, y1, x2, y2, r)) {
	    return;
	}
	if (d == "") {
	    moveTo(x1, y1);
	}
	const ax = cx - x1, ay = cy - y1;
	const bx = x2 - x1, by = y2 - y1;
	const la = Math.hypot(ax, ay), lb = Math.hypot(bx, by);
	const cross = ax * by - ay * bx;
	if (la == 0 || lb == 0 || r == 0 || Math.abs(cross) < 1e-9) {
	    lineTo(x1, y1);
	    return;
	}
	const angle = Math.acos((ax * bx + ay * by) / (la * lb));
	const t = r / Math.tan(angle / 2);
	lineTo(x1 + ax / la * t, y1 + ay / la * t);
	arcCommand(r, cross < 0 ? 1 : 0, x1 + bx / lb * t, y1 + by / lb * t);
    }

    const record = {
	beginPath() {
	    d = "";
	},
	closePath() {
	    if (d != "") {
		d += "Z";
		cx = x0;
		cy = y0;
	    }
	},
	moveTo: moveTo,
	lineTo: lineTo,
	arc: arc,
	arcTo: arcTo,
	ellipse(x, y, rx, ry, rotation, a1, a2, ccw) {
	    if (rx != ry) {
		cannot("ellipse");
	    }
	    // a rotated circle only starts elsewhere
	    arc(x, y, rx, a1 + rotation, a2 + rotation, ccw);
	},
	rect(x, y, w, h) {
	    if (finite(x, y, w, h)) {
		moveTo(x, y);
		lineTo(x + w, y);
		lineTo(x + w, y + h);
		lineTo(x, y + h);
		record.closePath();
	    }
	},
	fill(...args) {
	    if (args.length > 0) {
		cannot("fill with arguments");
		return;
	    }
	    const p = d != "" && paint("fill", real.fillStyle);
	    if (p) {
		emit('<path d="' + d + '"' + p + "/>");
	    }
	},
	stroke(...args) {
	    if (args.length > 0) {
		cannot("stroke with arguments");
		return;
	    }
	    const p = d != "" && paint("stroke", real.strokeStyle);
	    if (p) {
		if (real.getLineDash().length > 0) {
		    cannot("line dash");
		}
		emit('<path d="' + d + '" fill="none"' + p +
		     ' stroke-width="' + num(real.lineWidth) + '"' +
		     (real.lineJoin == "miter" ? ' stroke-miterlimit="10"' :
		      ' stroke-linejoin="' + real.lineJoin + '"') + "/>");
	    }
	},
	fillRect(x, y, w, h) {
	    if (!finite(x, y, w, h) || w == 0 || h == 0) {
		return;
	    }
	    const p = paint("fill", real.fillStyle);
	    if (p) {
		emit('<rect x="' + num(Math.min(x, x + w)) + '" y="' + num(Math.min(y, y + h)) +
		     '" width="' + num(Math.abs(w)) + '" height="' + num(Math.abs(h)) + '"' + p + "/>");
	    }
	},
	fillText(text, x, y, ...more) {
	    if (!finite(x, y) || esc(text).trim() == "") {
		return;
	    }
	    const p = paint("fill", real.fillStyle);
	    if (!p) {
		return;
	    }
	    const font = /^(bold )?([\d.]+)px /.exec(real.font);
	    const anchor = {left: "start", start: "start", center: "middle",
			    right: "end", end: "end"}[real.textAlign];
	    const baseline = {alphabetic: "alphabetic", middle: "central"}[real.textBaseline];
	    if (!font || !anchor || !baseline || more.length > 0) {
		cannot("text " + real.font + " " + real.textAlign + " " + real.textBaseline);
		return;
	    }
	    emit('<text x="' + num(x) + '" y="' + num(y) + '"' + p +
		 ' font-family="sans-serif" font-size="' + font[2] + '"' +
		 (font[1] ? ' font-weight="bold"' : "") +
		 ' text-anchor="' + anchor + '" dominant-baseline="' + baseline + '">' +
		 esc(text) + "</text>");
	},
	save() {
	    clipStack.push(clipped);
	},
	restore() {
	    if (clipStack.length > 0) {
		clipped = clipStack.pop();
	    }
	},
	clip() {
	    clipped = true;
	},
	// these change only state we read back from the real context
	measureText() {},
	setLineDash() {},
	getLineDash() {}
    };

    const knownProperties = ["fillStyle", "strokeStyle", "lineWidth", "lineJoin",
			     "font", "textAlign", "textBaseline"];

    function createRadialGradient(gx0, gy0, r0, gx1, gy1, r1) {
	const g = real.createRadialGradient(gx0, gy0, r0, gx1, gy1, r1);
	if (gx0 != gx1 || gy0 != gy1 || !(r0 < r1)) {
	    return g;     // not in gradients: noted if it is used
	}
	const rec = {x: gx1, y: gy1, r0: r0, r1: r1, stops: [], id: null};
	const addColorStop = g.addColorStop.bind(g);
	g.addColorStop = function (offset, stopColor) {
	    addColorStop(offset, stopColor);
	    // the color as hex, as the context reads colors back
	    const old = real.fillStyle;
	    real.fillStyle = stopColor;
	    rec.stops.push({offset: offset, color: real.fillStyle});
	    real.fillStyle = old;
	};
	gradients.set(g, rec);
	return g;
    }

    const ctx = new Proxy(real, {
	get(target, key) {
	    const v = target[key];
	    if (typeof v != "function") {
		return v;
	    }
	    if (key == "createRadialGradient") {
		return createRadialGradient;
	    }
	    return function (...args) {
		if (Object.prototype.hasOwnProperty.call(record, key)) {
		    try {
			record[key](...args);
		    } catch (e) {
			cannot(String(key) + ": " + e);
		    }
		} else {
		    cannot(String(key));
		}
		return v.apply(target, args);
	    };
	},
	set(target, key, value) {
	    // a name canvas contexts don't have (ctx.align) does nothing there;
	    // ask the prototype, as setting it once adds it to this context
	    if (key in Object.getPrototypeOf(target) && !knownProperties.includes(key)) {
		cannot(String(key));
	    }
	    target[key] = value;
	    return true;
	}
    });

    return {
	ctx: ctx,
	unsupported: unsupported,
	toSvg() {
	    if (unsupported.length > 0) {
		return null;
	    }
	    return '<svg xmlns="http://www.w3.org/2000/svg" width="' + width +
		'" height="' + height + '" viewBox="0 0 ' + width + " " + height + '">' +
		(defs.length > 0 ? "<defs>" + defs.join("") + "</defs>" : "") +
		body.join("\n") + "</svg>\n";
	}
    };
}
