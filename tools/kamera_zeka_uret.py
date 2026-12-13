# -*- coding: utf-8 -*-
"""Kamera zekâsının (piksel çözümlemesi, öneri, konuşan yönlendirme, kadraj tarifi, kâğıt kenarları, karenin sorunu, hareket takibi,
deneme teşhisi, yazı satırlarından kadraj notu, soru parçaları ve kapsam, yazı yönü, sayfa denetimi cümleleri) özdeşlik sınamasını üretir:
Windows programı ne ölçüyor / ne diyorsa telefon da AYNISINI yapmalıdır.
Kullanım: python3 tools/kamera_zeka_uret.py <Windows klasörü> > test/kamera_zeka_test.dart"""
import itertools
import json
import os
import random
import sys
import tempfile

os.environ.setdefault("SK_HOME", tempfile.mkdtemp(prefix="ea_zeka_uret_"))
sys.path.insert(0, sys.argv[1])
import numpy as np                     # noqa: E402
import sk.framing as FR                # noqa: E402
import sk.guidance as G                # noqa: E402
import sk.imaging as I                 # noqa: E402
import sk.say as S                     # noqa: E402
import sk.spotter as SP                # noqa: E402


def d(v):
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, float):
        return repr(v) if v == v and abs(v) != float("inf") else "double.nan"
    if isinstance(v, (list, tuple)):
        return "[" + ", ".join(d(x) for x in v) + "]"
    if isinstance(v, dict):
        return "{" + ", ".join("%s: %s" % (d(k), d(x)) for k, x in v.items()) + "}"
    if isinstance(v, set):
        return "{" + ", ".join(d(x) for x in sorted(v)) + "}" if v else "<String>{}"
    return json.dumps(v, ensure_ascii=False).replace("$", "\\$")


out = []


def eq(dart, value):
    out.append("    expect(%s, %s);" % (dart, d(value)))


def near(dart, value, tol=1e-9):
    out.append("    expect(%s, closeTo(%r, %r));" % (dart, float(value), max(tol, abs(float(value)) * tol)))


def take():
    global out
    lines, out = out, []
    return lines


# ============================================================ 1) sentetik görüntülerde piksel çözümlemesi
def h32(x, y, seed):
    return ((x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)) & 0x7FFFFFFF


def synth(w, h, page, text, gap, glyph, seed, cols=None, glare=None):
    """Telefondaki sınamada aynısı vardır (synth): koyu zemin, açık kâğıt, satır satır harf benzeri şekiller."""
    img = np.full((h, w), 45, np.uint8)
    img[int(page[2] * h):int(page[3] * h), int(page[0] * w):int(page[1] * w)] = 225
    for a, b in (cols or [(text[0], text[1])]):
        y = int(text[2] * h)
        while y + glyph < int(text[3] * h):
            x = int(a * w)
            while x + glyph < int(b * w):
                r = h32(x, y, seed)
                gw = 4 + r % 5
                if r % 100 < 85:
                    img[y:y + glyph, x:x + 2] = 30
                    img[y:y + 2, x:x + gw] = 30
                    img[y + glyph - 2:y + glyph, x:x + gw] = 30
                x += gw + 3
            y += gap
    if glare:
        img[int(glare[2] * h):int(glare[3] * h), int(glare[0] * w):int(glare[1] * w)] = 255
    return img


CASES = {
    "orta": dict(page=(0.2, 0.8, 0.12, 0.96), text=(0.25, 0.75, 0.2, 0.9)),
    "sol_kesik": dict(page=(0.0, 0.6, 0.12, 0.96), text=(0.0, 0.5, 0.2, 0.9)),
    "genis": dict(page=(0.0, 1.0, 0.12, 1.0), text=(0.0, 1.0, 0.15, 0.95)),
    "kucuk": dict(page=(0.25, 0.75, 0.2, 0.9), text=(0.4, 0.62, 0.42, 0.64)),
    "iki_sutun": dict(page=(0.05, 0.95, 0.12, 0.96), text=(0, 0, 0.2, 0.9), cols=[(0.08, 0.45), (0.55, 0.92)]),
    "parlama": dict(page=(0.15, 0.85, 0.12, 0.96), text=(0.2, 0.8, 0.2, 0.9), glare=(0.35, 0.6, 0.4, 0.62)),
    "alt_bos": dict(page=(0.2, 0.8, 0.12, 0.96), text=(0.25, 0.75, 0.15, 0.4)),
}
W, H, GAP, GLYPH = 640, 360, 9, 5
images = {}
for name, kw in CASES.items():
    images[name] = synth(W, H, kw["page"], kw["text"], GAP, GLYPH, 7, kw.get("cols"), kw.get("glare"))
images["duz"] = np.full((H, W), 128, np.uint8)
images["bulanik"] = G.box_blur(images["orta"].astype(np.float64), 2).astype(np.uint8)

dart_cases = []
for name, kw in CASES.items():
    dart_cases.append("    '%s': synth(%d, %d, %s, %s, %d, %d, 7, cols: %s, glare: %s)," % (
        name, W, H, d(list(kw["page"])), d(list(kw["text"])), GAP, GLYPH, d([list(c) for c in kw.get("cols", [])]) if kw.get("cols") else "null",
        d(list(kw["glare"])) if kw.get("glare") else "null"))


def metrics_checks(var, m):
    eq("%s.hasPage" % var, m.has_page)
    eq("%s.hasText" % var, m.has_text)
    eq("%s.cells" % var, m.cells)
    near("%s.paper" % var, m.paper)
    near("%s.x0" % var, m.x0)
    near("%s.x1" % var, m.x1)
    near("%s.y0" % var, m.y0)
    near("%s.y1" % var, m.y1)
    eq("%s.glyphs" % var, m.glyphs)
    near("%s.glyphShare" % var, m.glyph_share)
    near("%s.glare" % var, m.glare)
    near("%s.sharp" % var, m.sharp, 1e-7)
    eq("%s.columns.length" % var, len(m.columns))
    for k, c in enumerate(m.columns):
        near("%s.columns[%d].x0" % (var, k), c.x0)
        near("%s.columns[%d].x1" % (var, k), c.x1)
        near("%s.columns[%d].y0" % (var, k), c.y0)
        near("%s.columns[%d].y1" % (var, k), c.y1)
        eq("%s.columns[%d].cells" % (var, k), c.cells)
        near("%s.columns[%d].sharp" % (var, k), c.sharp, 1e-7)
    eq("%s.summary" % var, m.summary)
    eq("gd.documentVerdict(%s)" % var, G.document_verdict(m))


for name, img in images.items():
    for orient in ("normal", "right90", "left90", "rotate180") if name in ("orta", "sol_kesik", "iki_sutun") else ("normal",):
        L = G.binned_luma(img)
        src = "images['%s']!" % name
        var = "m"
        out.append("    {")
        out.append("      final g = %s;" % src)
        m = G.analyze(img, orient)
        out.append("      final m = gd.analyzeGray(g, %d, %d, orientation: '%s')!;" % (W, H, orient))
        metrics_checks(var, m)
        for floor in (0.3, 0.45, 0.6):
            for glare_on in (True, False):
                c, _ = G.config_from_settings({"guidance_glare": glare_on, "guidance_sharpness": 1}, orient)
                dd = G.decide(m, c, floor)
                out.append("      {")
                out.append("        final (c, _) = gd.configFor(glare: %s, sharpness: 1, orientation: '%s');" % (d(glare_on), orient))
                out.append("        final dd = gd.decide(m, c, %r);" % floor)
                eq("dd.advice", dd.advice)
                near("dd.fill", dd.fill)
                near("dd.scale", dd.scale)
                near("dd.shift", dd.shift)
                out.append("      }")
        Lr = L if orient == "normal" else G.reorient(L, orient)
        q = G.page_quad(Lr, G.SKIP_TOP if orient == "normal" else 0.0)
        out.append("      final lr = %s;" % ("gd.binnedLuma(g, %d, %d)!" % (W, H) if orient == "normal"
                                              else "gd.reorient(gd.binnedLuma(g, %d, %d)!, '%s')" % (W, H, orient)))
        out.append("      final q = gd.pageQuad(lr, band: %r);" % (G.SKIP_TOP if orient == "normal" else 0.0))
        if q is None:
            eq("q", None)
        else:
            out.append("      expect(q, isNotNull);")
            for k, (x, y) in enumerate(q[0]):
                near("q!.$1[%d].$1" % k, x)
                near("q!.$1[%d].$2" % k, y)
            near("q!.$2", q[1])
        e = G.detect_edges(img, orient)
        out.append("      final e = gd.detectEdges(g, %d, %d, orientation: '%s');" % (W, H, orient))
        if e is None:
            eq("e", None)
        else:
            eq("e!.summary", e.summary)
            eq("e!.cutSides", e.cut_sides)
            eq("e!.isReliable", e.is_reliable)
            near("e!.area", e.area)
        boxes = I.text_boxes(Lr)
        out.append("      final tb = imaging.textBoxes(lr);")
        eq("tb.length", len(boxes))
        for pref in ("normal", "right90"):
            asp = (Lr.shape[1] / float(Lr.shape[0]))
            eq("imaging.probeHint(tb, %r, '%s')" % (asp, pref), I.probe_hint(boxes, asp, pref))
        out.append("    }")
pixels = take()

# ============================================================ 2) öneri, konuşan yönlendirme, tarif, kenarlar
c = G.GuidanceConfig()
random.seed(20261211)
for _ in range(120):
    x0 = round(random.choice([0.0, 0.005, 0.01, 0.03, 0.1, 0.2, 0.3, 0.4]), 3)
    x1 = round(min(1.0, x0 + random.choice([0.1, 0.2, 0.3, 0.5, 0.6, 0.8, 1.0])), 3)
    y0 = round(random.choice([0.075, 0.08, 0.1, 0.2, 0.4]), 3)
    y1 = round(min(1.0, y0 + random.choice([0.1, 0.2, 0.4, 0.6, 0.9])), 3)
    cells = random.choice([20, 60, 120, 400])
    sharp = random.choice([0.2, 0.4, 0.5, 0.9])
    frac = random.choice([1.0, 0.5])
    glare = random.choice([0.0, 0.03, 0.05])
    e = G.evaluate(x0, x1, y0, y1, cells, sharp, frac, glare, c, 0.45)
    call = "gd.evaluate(%r, %r, %r, %r, %d, %r, %r, %r, gd.GuidanceConfig(), 0.45)" % (x0, x1, y0, y1, cells, sharp, frac, glare)
    out.append("    {")
    out.append("      final e = %s;" % call)
    eq("e.advice", e.advice)
    near("e.fill", e.fill)
    near("e.scale", e.scale)
    near("e.shift", e.shift)
    out.append("    }")
for s_ in (0.0, 0.03, 0.05, 0.1, 0.14, 0.3):
    eq("gd.amountWord(%r)" % s_, G.amount_word(s_))


def met(x0, x1, y0=0.2, y1=0.8, sharp=1.0, glare=0.0, has_text=True, has_page=True, cells=600, cols=None):
    m = G.PageMetrics()
    m.has_page, m.has_text = has_page, has_text
    m.x0, m.x1, m.y0, m.y1, m.cells, m.sharp, m.glare, m.glyphs, m.glyph_share = x0, x1, y0, y1, cells, sharp, glare, 200, 0.95
    if cols:
        m.columns = [G.ColumnBox(*cc) for cc in cols]
    return m


def met_dart(x0, x1, y0=0.2, y1=0.8, sharp=1.0, glare=0.0, has_text=True, has_page=True, cells=600, cols=None):
    cs = "" if not cols else "..columns = [%s]" % ", ".join("gd.ColumnBox(%r, %r, %r, %r, %d, %r)" % tuple(cc) for cc in cols)
    return ("(gd.PageMetrics()..hasPage = %s..hasText = %s..x0 = %r..x1 = %r..y0 = %r..y1 = %r..cells = %d..sharp = %r..glare = %r..glyphs = 200"
            "..glyphShare = 0.95%s)" % (d(has_page), d(has_text), x0, x1, y0, y1, cells, sharp, glare, cs))


SEQS = {
    "uygun": [(0.2, 0.8, 1.0, 0.0)] * 5,
    "sol_sonra_uygun": [(0.0, 0.6, 1.0, 0.0)] * 30 + [(0.2, 0.8, 1.0, 0.0)] * 4,
    "uzak": [(0.0, 1.0, 1.0, 0.0)] * 60,
    "kucuk": [(0.4, 0.55, 1.0, 0.0, 0.4, 0.55)] * 30,
    "bulanik": [(0.2, 0.8, 0.2, 0.0)] * 50,
    "parlama": [(0.2, 0.8, 1.0, 0.1)] * 50,
    "gidis": [(0.0, 0.6, 1.0, 0.0)] * 6 + [(0.0, 0.7, 1.0, 0.0)] * 6 + [(0.05, 0.5, 1.0, 0.0)] * 20 + [(0.4, 1.0, 1.0, 0.0)] * 20,
}
for name, seq in SEQS.items():
    for describe in (False, True):
        eng = G.GuidanceEngine(describe=describe)
        out.append("    {")
        out.append("      final eng = gd.GuidanceEngine(describe: %s);" % d(describe))
        out.append("      final got = <String>[];")
        expected = []
        for k, item in enumerate(seq):
            x0, x1, sharp, glare = item[:4]
            y0, y1 = (item[4], item[5]) if len(item) > 4 else (0.2, 0.8)
            t = k * 0.25
            still = 0.1 if k in (3, 4) else 1.0
            r = eng.step(met(x0, x1, y0, y1, sharp, glare), t, still)
            expected.append("%s|%s|%s|%s" % (r["advice"], r["speak"], r["capture"], r["status"]))
            out.append("      { final r = eng.step(%s, %r, %r); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }"
                       % (met_dart(x0, x1, y0, y1, sharp, glare), t, still))
        out.append("      expect(got, %s);" % d([x.replace("None", "null") for x in expected]))
        out.append("    }")
for a in ("move_left", "move_right", "move_up", "move_down", "farther", "closer", "no_text", "blurry", "glare", "ok"):
    eng = G.GuidanceEngine()
    for again, trend, stuck in itertools.product((False, True), ("steady", "better", "worse", "overshoot"), (False, True)):
        eq("gd.GuidanceEngine().phrase('%s', again: %s, trend: '%s', stuck: %s)" % (a, d(again), trend, d(stuck)), eng.phrase(a, again, trend, stuck))
    eq("gd.GuidanceEngine().statusText('%s')" % a, eng.status_text(a))
parts_sets = [[G.Part()], [G.Part(left=True)], [G.Part(top=True, bottom=True)], [G.Part(), G.Part()], [G.Part(right=True), G.Part()],
              [G.Part(), G.Part(bottom=True)], [G.Part(left=True), G.Part(left=True)], [G.Part(top=True), G.Part(left=True)],
              [G.Part(), G.Part(), G.Part()], [G.Part(top=True), G.Part(), G.Part(bottom=True)], [G.Part(left=True)] * 3,
              [G.Part()] * 4, [G.Part(), G.Part(top=True), G.Part(), G.Part()]]


def part_dart(p):
    return "gd.Part(left: %s, right: %s, top: %s, bottom: %s)" % (d(p.left), d(p.right), d(p.top), d(p.bottom))


EDGES = [None, [(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], [(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)],
         [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], [(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)],
         [(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)]]
for ps in parts_sets:
    for pts in EDGES:
        e = None if pts is None else G.PageEdges(pts, 0.9)
        edart = "null" if pts is None else "gd.PageEdges([%s], 0.9)" % ", ".join("(%r, %r)" % p for p in pts)
        eq("gd.describeScene([%s], %s)" % (", ".join(part_dart(p) for p in ps), edart), G.describe_scene(ps, e))
for pts in EDGES[1:]:
    for ins in ("normal", "right90", "left90", "rotate180"):
        e = G.PageEdges(pts, 0.8, G.band_insets(ins))
        out.append("    {")
        out.append("      final e = gd.PageEdges([%s], 0.8, gd.bandInsets('%s'));" % (", ".join("(%r, %r)" % p for p in pts), ins))
        for side in G.SIDES:
            near("e.gap('%s')" % side, e.gap(side))
            eq("e.state('%s')" % side, e.state(side))
        eq("e.summary", e.summary)
        eq("e.allClear", e.all_clear)
        near("e.area", e.area)
        eq("e.isReliable", e.is_reliable)
        f = e.in_frame(0.2, 0.8, 0.3, 0.7)
        for k in range(4):
            near("e.inFrame(0.2, 0.8, 0.3, 0.7).$%d" % (k + 1), f[k])
        eq("e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01)", e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01))
        out.append("    }")
for cols in (None, [(0.05, 0.45, 0.2, 0.8, 300, 0.9), (0.55, 0.95, 0.2, 0.8, 300, 0.9)]):
    for (x0, x1) in ((0.2, 0.8), (0.0, 0.5), (0.3, 1.0)):
        for pts in (None, EDGES[1], EDGES[2]):
            m = met(x0, x1, cols=cols)
            m.edges = None if pts is None else G.PageEdges(pts, 0.9, G.band_insets("normal"))
            md = met_dart(x0, x1, cols=cols)
            edart = "null" if pts is None else "gd.PageEdges([%s], 0.9, gd.bandInsets('normal'))" % ", ".join("(%r, %r)" % p for p in pts)
            out.append("    {")
            out.append("      final m = %s..edges = %s;" % (md, edart))
            eq("gd.usableEdges(m) == null", G.usable_edges(m) is None)
            eq("gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m))", G.describe_scene(G.scene_parts(m, c), G.usable_edges(m)))
            out.append("    }")
tr = G.PageEdgeTracker()
out.append("    {")
out.append("      final tr = gd.PageEdgeTracker();")
e1 = G.PageEdges(EDGES[1], 0.9)
e2 = G.PageEdges(EDGES[2], 0.9)
for t, e, name in ((0.0, e1, "e1"), (0.5, e1, "e1"), (0.6, e1, "e1"), (1.2, e1, "e1"), (2.0, e2, "e2"), (3.0, e2, "e2"), (4.3, e2, "e2"), (7.4, e2, "e2")):
    eq("tr.due(%r)" % t, tr.due(t))
    if tr.due(t):
        tr.ingest(e, t)
        out.append("      tr.ingest(gd.PageEdges([%s], 0.9), %r);" % (", ".join("(%r, %r)" % p for p in (EDGES[1] if name == "e1" else EDGES[2])), t))
out.append("    }")
advice = take()

# ============================================================ 3) karenin sorunu, hareket, teşhis
DEC = [None, ("ok", 0.5), ("no_text", 0.0), ("blurry", 0.8), ("blurry", 0.5), ("closer", 0.3), ("farther", 0.9), ("glare", 0.5),
       ("move_left", 0.5), ("move_right", 0.5), ("move_up", 0.5)]
for damaged, unreadable, still, dec, tilt in itertools.product((False, True), (False, True), (False, True), DEC, (None, 5.0, 15.0, -20.0)):
    dd = None if dec is None else G.GuidanceDecision(dec[0], dec[1])
    ddart = "null" if dec is None else "gd.GuidanceDecision('%s', fill: %r)" % dec
    eq("gd.judgeShot(damaged: %s, unreadable: %s, still: %s, advice: %s, tilt: %s)" % (d(damaged), d(unreadable), d(still), ddart, d(tilt)),
       G.judge(damaged, unreadable, still, dd, tilt))
random.seed(5)
for _ in range(60):
    counts = {k: random.choice([0, 0, 1, 3, 5, 8]) for k in random.sample(G.ISSUES, random.randint(0, 6))}
    counts = {k: v for k, v in counts.items() if v}
    valid = random.choice([0, 3, 4, 8, 12])
    mf = G.main_faults(counts)
    eq("two(gd.mainFaults(%s))" % (d(counts) if counts else "<String, int>{}"), None if mf is None else list(mf))
    eq("gd.mainHint(%s, %d)" % (d(counts) if counts else "<String, int>{}", valid), G.main_hint(counts, valid))
    eq("gd.issuesLog(%s)" % (d(counts) if counts else "<String, int>{}"), G.issues_log(counts))
for a in G.ISSUES:
    for fast in (False, True):
        eq("gd.issueSentence('%s', fast: %s)" % (a, d(fast)), G.issue_sentence(a, fast))
        for b in (None, "focus", "damaged"):
            eq("gd.faultText('%s', second: %s, fast: %s)" % (a, d(b), d(fast)), G.fault_text(a, b, fast))
for lines in ([], [(10.0, 0.3)] * 3, [(10.0, 0.3), (12.0, 0.3), (14.0, 0.3), (16.0, 0.2)], [(1.0, 0.1)] * 6, [(-20.0, 0.5), (-18.0, 0.4), (-16.0, 0.3), (3.0, 0.2), (40.0, 0.9)]):
    eq("gd.tiltMedian(%s)" % ("<(double, double)>[]" if not lines else "[%s]" % ", ".join("(%r, %r)" % l for l in lines)), G.tilt_median(lines))
random.seed(9)
for n in (0, 5, 25, 60):
    samples = [(k * 0.1, round(random.uniform(-0.08, 0.08), 4), round(random.uniform(-0.03, 0.03), 4), 0.1) for k in range(n)]
    r = G.summarize_motion(samples, 2)
    sd = "<(double, double, double, double)>[]" if not samples else "[%s]" % ", ".join("(%r, %r, %r, %r)" % x for x in samples)
    out.append("    {")
    out.append("      final r = gd.summarizeMotion(%s, 2);" % sd)
    eq("r.samples", r.samples)
    near("r.medianSpeed", r.median_speed)
    near("r.fastShare", r.fast_share)
    near("r.movingShare", r.moving_share)
    near("r.extentX", r.extent_x)
    near("r.extentY", r.extent_y)
    eq("r.isFast", r.is_fast)
    eq("r.barelyMoved", r.barely_moved)
    eq("r.logText", r.log_text)
    out.append("    }")
for windows, readable, med, nums, dmg, issues, judged, valid in (
        (0, 0, 0.0, [], 0, {}, 0, 0), (30, 0, 20.0, [], 3, {}, 0, 0), (30, 0, 200.0, [], 3, {}, 0, 0), (30, 5, 200.0, [1], 0, {}, 0, 0),
        (30, 20, 300.0, [1, 2, 4, 7], 2, {"cut_left": 10}, 20, 18), (30, 20, 300.0, [1, 2], 2, {"damaged": 12, "motion": 8}, 20, 6)):
    dg = G.CaptureDiagnosis(windows, readable, med, nums, dmg, issues, judged, valid)
    call = "gd.CaptureDiagnosis(windows: %d, readableWindows: %d, medianSharpness: %r, numbers: %s, damagedWindows: %d, issues: %s, judgedFrames: %d, validFrames: %d)" % (
        windows, readable, med, d(nums) if nums else "<int>[]", dmg, d(issues) if issues else "<String, int>{}", judged, valid)
    eq("%s.hint" % call, dg.hint)
    eq("%s.unsendable" % call, dg.unsendable)
    eq("%s.spoken" % call, dg.spoken)
    eq("%s.report(30, 300, 25, 20)" % call, dg.report(30, 300, 25, 20))
for nums in ([], [1, 2, 3], [1, 3, 6, 10], [5, 7, 8, 11, 12, 15]):
    eq("gd.gaps(%s)" % (d(nums) if nums else "<int>[]"), G.gaps(nums))
    eq("gd.numberList(%s)" % (d(nums) if nums else "<int>[]"), G.number_list(nums))
eq("gd.incompleteAnswers([4, 9], [1, 4, 9])", G.incomplete_answers([4, 9], [1, 4, 9]))
eq("gd.incompleteAnswers([1, 2, 3, 4], [1, 2, 3, 4])", G.incomplete_answers([1, 2, 3, 4], [1, 2, 3, 4]))
issue = take()

# ============================================================ 4) yazı satırlarından kadraj notu, parçalar, kapsam
random.seed(20261212)
TEXTS = ["12. Aşağıdakilerden hangisi doğrudur bir soru", "metni devam ediyor burada uzun bir satır", "A) birinci seçenek metni",
         "B) ikinci seçenek metni", "C) üçüncü seçenek metni", "D) dördüncü seçenek metni", "E) beşinci seçenek metni",
         "13. Bir sonraki soru başlıyor ama", "devamında küçük harfle süren satır", "Paragraf metni burada sürüyor ve bitmiyor",
         "Cümle burada bitiyor.", "A) The first option", "E in which stage", "xyz qwrt", "24", "(E) son şık"]


def random_lines():
    n = random.choice([0, 1, 3, 5, 8, 12])
    lines = []
    two = random.random() < 0.3
    for i in range(n):
        text = random.choice(TEXTS)
        if two:
            x0 = random.choice([0.05, 0.1]) if i % 2 == 0 else random.choice([0.55, 0.6])
            x1 = x0 + random.choice([0.2, 0.3, 0.35])
        else:
            x0 = random.choice([0.0, 0.005, 0.05, 0.1, 0.2, 0.45])
            x1 = min(1.0, x0 + random.choice([0.08, 0.3, 0.5, 0.7, 0.95]))
        y0 = round(random.choice([0.0, 0.05, 0.08]) + i * 0.07, 3)
        y1 = round(min(1.0, y0 + random.choice([0.03, 0.04])), 3)
        if random.random() < 0.1:
            y1 = 1.0
        lines.append((text, round(x0, 3), y0, round(x1, 3), y1))
    return lines


def lines_dart(lines):
    return "<fr.FullLine>[%s]" % ", ".join("(%s, %r, %r, %r, %r)" % (d(t), a, b, c2, e) for t, a, b, c2, e in lines)


def spot_dart(lines):
    return "<SpotLine>[%s]" % ", ".join("SpotLine(%s, %r, %r, %r, %r)" % (d(t), y0, (x0 + x1) / 2, x0, x1) for t, x0, y0, x1, y1 in lines)


for word in ("Deneme", "dEnEme", "xyz", "A", "Ab", "24", "12345", "kitap-defter", "ÖĞRENCİ", "'tis"):
    eq("fr.isPlausibleWord(%s)" % d(word), FR.is_plausible_word(word))
for text in TEXTS:
    eq("fr.words(%s)" % d(text), FR.words(text))
    near("fr.plausibleRatio(%s)" % d(text), FR.plausible_ratio(text))
    eq("imaging.textSense(%s)" % d(text), I.text_sense(text))
    eq("(fr.rowWords(%s).toList()..sort())" % d(text), sorted(FR.row_words(text)))
# ters okunmuş tam sayfa: yüzlerce anlamsız sözcüğe birkaç işlev sözcüğü denk gelir (yoğunluk %5'in altı)
for text in ("de an in " + "xqzt " * 120, "de da ve in on it " + "ızağ rbek " * 70, "the of and to in " * 3 + "lorem " * 40,
             "Bu bir deneme ve çok güzel bir metin için yazıldı " * 12, "de " + "xq " * 19, "de " + "xq " * 20, "de da " + "xq " * 39):
    eq("imaging.textSense(%s)" % d(text), I.text_sense(text))
pieces_frames = []
METS = [(0.2, 0.8, 0.2, 0.85, None), (0.2, 0.8, 0.2, 0.85, 1), (0.0, 0.6, 0.2, 0.8, None), (0.3, 0.6, 0.55, 0.8, 2), (0.2, 0.8, 0.1, 0.5, 2),
        (0.2, 0.8, 0.2, 0.85, 2)]
for k in range(45):
    lines = random_lines()
    skip = random.choice([0.0, 0.075])
    v = FR.make_view_lines(lines, skip, 16 / 9.0)
    out.append("    {")
    out.append("      final v = fr.makeViewLines(%s, skipTop: %r, aspect: %r);" % (lines_dart(lines), skip, 16 / 9.0))
    eq("v.chars", v.chars)
    eq("v.sense", v.sense)
    eq("v.ignored", v.ignored)
    eq("v.completeQuestions", v.complete_questions)
    eq("v.topComplete", v.top_complete)
    eq("v.bottomComplete", v.bottom_complete)
    eq("v.paragraph", v.paragraph)
    eq("v.cutReason", v.cut_reason)
    eq("v.questions", v.questions)
    eq("v.nextQuestion", v.next_question)
    eq("v.topCut", v.top_cut)
    eq("v.bottomCut", v.bottom_cut)
    eq("v.coverageText", v.coverage_text)
    eq("v.shortCoverage", v.short_coverage)
    eq("(v.wordSet.toList()..sort())", sorted(v.words))
    eq("(v.anchor.toList()..sort())", sorted(v.anchor))
    eq("v.anchorHead", v.anchor_head)
    eq("fr.questionsText(v)", FR.questions_text(v))
    for mi, (x0, x1, y0, y1, ei) in enumerate(METS):
        m = met(x0, x1, y0, y1)
        m.edges = None if ei is None else G.PageEdges(EDGES[ei], 0.9, G.band_insets("normal"))
        eq("fr.describe(ms[%d], v)" % mi, FR.describe(m, v))
        for fr_, plan, cont, turn in ((False, "any", None, 0), (True, "any", None, 1), (True, "whole", None, 0), (True, "halves", True, 0),
                                      (True, "halves", False, 3), (True, "halves", None, 2)):
            if (mi + k) % 2 and fr_:
                continue
            kind, text = FR.note(m, v, first_readable=fr_, plan=plan, continuing=cont, turn=turn)
            eq("two(fr.note(ms[%d], v, firstReadable: %s, plan: '%s', continuing: %s, turn: %d))" % (mi, d(fr_), plan, d(cont), turn), [kind, text])
    out.append("    }")
    ps = FR.pieces([(t, y0, (x0 + x1) / 2, x0, x1) for t, x0, y0, x1, y1 in lines])
    eq("fr.pieces(%s).map((p) => p.summary).toList()" % spot_dart(lines), [p.summary for p in ps])
    if ps:
        pieces_frames.append((lines, ps))
for start in range(0, len(pieces_frames), 4):
    group = pieces_frames[start:start + 6]
    cov = FR.make_coverage([ps for _, ps in group] * 2)
    frames = ", ".join("fr.pieces(%s)" % spot_dart(lines) for lines, _ in group)
    out.append("    {")
    out.append("      final f = [%s];" % frames)
    out.append("      final cov = fr.makeCoverage([...f, ...f]);")
    eq("cov.logText", cov.log_text)
    eq("cov.incomplete", cov.incomplete)
    eq("fr.unseen({1, 12, 13, 24}, cov)", FR.unseen({1, 12, 13, 24}, cov))
    out.append("    }")
framing = take()

# ============================================================ 5) yazı yönü
TABLES = [
    {"normal": (10, 0), "right90": (120, 5), "left90": (20, 0), "rotate180": (5, 0)},
    {"normal": (100, 4), "right90": (0, 0), "left90": (0, 0), "rotate180": (90, 0)},
    {"normal": (100, 0), "right90": (0, 0), "left90": (0, 0), "rotate180": (90, 4)},
    {"normal": (30, 0), "right90": (70, 3), "left90": (95, 0), "rotate180": (10, 0)},
    {"normal": (0, 0), "right90": (0, 0), "left90": (0, 0), "rotate180": (0, 0)},
    {"normal": (70, 1), "right90": (65, 4), "left90": (61, 4), "rotate180": (50, 0)},
    # yan çekim: her yönde çok harf okunur ama yalnız doğru yön anlamlıdır
    {"normal": (1800, 2), "right90": (2000, 2), "left90": (2400, 92), "rotate180": (2030, 2)},
    {"normal": (1500, 1), "right90": (2300, 80), "left90": (1600, 0), "rotate180": (1400, 2)},
    # anlamsız harflere birkaç işlev sözcüğü denk gelmiş (zayıf) / az işlev sözcüklü ama gerçek Türkçe yazı (güçlü)
    {"normal": (1800, 13), "right90": (2000, 4), "left90": (2400, 92), "rotate180": (2030, 5)},
    {"normal": (2000, 30), "right90": (1900, 3), "left90": (2100, 70), "rotate180": (1800, 2)},
]
for k, table in enumerate(TABLES):
    tdart = "{%s}" % ", ".join("'%s': (%d, %d)" % (o, v[0], v[1]) for o, v in table.items())
    for pref in G.ORIENTATIONS:
        for hint in (None, ["right90", "left90"], ["normal", "rotate180"]):
            o, val, hinted = I.find_orientation(pref, lambda q, t=table: (t[q][1], t[q][0]), (lambda h=hint: h), lambda v: v if v is not None else 0)
            out.append("    {")
            out.append("      final t = %s;" % tdart)
            out.append("      final r = imaging.findOrientation<int>('%s', (q) => (t[q]!.$2, t[q]!.$1), hint: () => %s, sense: (v) => v ?? 0);"
                       % (pref, d(hint)))
            eq("[r.$1, r.$2, r.$3]", [o, val, hinted])
            out.append("    }")
orientation = take()

# ============================================================ 6) sayfa denetimi ve kamera ayarı cümleleri
random.seed(11)
for _ in range(40):
    counts = {k: random.choice([1, 2, 5, 9]) for k in random.sample(G.ISSUES, random.randint(0, 4))}
    v, dmg, bl = random.choice([2, 5, 12]), random.choice([0, 3, 9]), random.choice([0, 2, 6])
    for fast in (False, True):
        q = {"valid": v, "damaged": dmg, "blurry": bl, "issues": counts}
        eq("reviewQualityText(2, valid: %d, damaged: %d, blurry: %d, issues: %s, fast: %s)" % (v, dmg, bl, d(counts) if counts else "<String, int>{}", d(fast)),
           S.review_quality_text(2, q, fast))
        eq("reviewText(3, %d, %d, fast: %s)" % (dmg, bl, d(fast)), S.review_text(3, dmg, bl, fast))
for page, good, seen, barely, hint, fault in itertools.product((1, 4), (True, False), ([], [1, 2, 3]), (False, True), (None, "cut_left", "tilt_rising"),
                                                               (None, "focus")):
    eq("nextPageText(%d, good: %s, seen: %s, barelyMoved: %s, hint: %s, fault: %s)" % (page, d(good), d(seen) if seen else "const <int>[]", d(barely), d(hint), d(fault)),
       S.next_page_text(page, good, seen, barely, hint, fault))
for v, dmg, bl, dirty in itertools.product((0, 3, 6), (0, 2, 5), (0, 1), (0, 2, 4)):
    eq("isRough(%d, %d, %d, %d)" % (v, dmg, bl, dirty), S.is_rough(v, dmg, bl, dirty))
for fast in (False, True):
    eq("roughText(%s)" % d(fast), S.rough_text(fast))
for answered, incomplete, auto in itertools.product(([], [1, 2, 4, 5, 8], list(range(1, 30, 2)), [1, 3]), ([], [4], [1, 3], [1, 3, 4, 5]), (False, True)):
    eq("pageNote(%s, %s, auto: %s)" % (d(answered) if answered else "<int>[]", d(incomplete) if incomplete else "<int>[]", d(auto)),
       S.page_note(answered, incomplete, auto))
for o in G.ORIENTATIONS:
    for vertical, already in itertools.product((False, True), (False, True)):
        eq("cameraFrame(%s, '%s', already: %s)" % (d(vertical), o, d(already)), S.camera_frame(vertical, o, already))
    for already in (False, True):
        eq("cameraOrientation('%s', already: %s)" % (o, d(already)), S.camera_orientation(o, already))
for vf in (False, True):
    eq("cameraOrientationRefused(%s)" % d(vf), S.camera_orientation_refused(vf))
for level, already in itertools.product((0, 1, 2), (False, True)):
    eq("cameraEnhancement(%d, already: %s)" % (level, d(already)), S.camera_enhancement(level, already))
for on, already in itertools.product((True, False), (True, False)):
    eq("cameraVideoSend(%s, already: %s)" % (d(on), d(already)), S.camera_video_send(on, already))
for seconds, clamped, already in itertools.product((3, 8, 15), (True, False), (True, False)):
    eq("cameraVideoSeconds(%d, clamped: %s, already: %s)" % (seconds, d(clamped), d(already)), S.camera_video_seconds(seconds, clamped, already))
for seconds in (10, 60, 120):
    eq("trialIntro(%d)" % seconds, S.trial_intro(seconds))
for diag in ("", "Yazı kadraja sığmıyor, iki yandan taşıyor. Kamerayı sayfadan biraz uzaklaştırın."):
    for place in ("telefonda kayıt klasöründeki", "bilgisayarda kayıt klasöründeki"):
        eq("trialDone(%s, place: %s)" % (d(diag), d(place)), S.trial_done(diag, place))
eq("trialDone('')", S.trial_done("", "telefonda kayıt klasöründeki"))
for dart, py in (("saySlowDown", "SLOW_DOWN"), ("sayHoldStill", "HOLD_STILL"), ("slowDownEvery", "SLOW_DOWN_EVERY"), ("earlyFinishAfter", "EARLY_FINISH_AFTER"),
                 ("minRoughFrames", "MIN_ROUGH_FRAMES"), ("roughShare", "ROUGH_SHARE"), ("sayManyMissing", "MANY_MISSING"),
                 ("maxListedMissing", "MAX_LISTED_MISSING")):
    eq(dart, getattr(S, py))
say = take()

DART_SYNTH = r'''
/// İki öğeli kaydı listeye çevirir (karşılaştırma için).
List<Object?>? two((Object?, Object?)? r) => r == null ? null : [r.$1, r.$2];
/// Windows üretecindeki synth ile aynı sentetik sayfa (koyu zemin, açık kâğıt, harf benzeri şekiller).
int h32(int x, int y, int seed) => ((x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)) & 0x7FFFFFFF;

Uint8List synth(int w, int h, List<double> page, List<double> text, int gap, int glyph, int seed, {List<List<double>>? cols, List<double>? glare}) {
  final img = Uint8List(w * h)..fillRange(0, w * h, 45);
  void fill(int x0, int x1, int y0, int y1, int v) {
    for (var y = y0; y < y1 && y < h; y++) {
      for (var x = x0; x < x1 && x < w; x++) {
        img[y * w + x] = v;
      }
    }
  }

  fill((page[0] * w).toInt(), (page[1] * w).toInt(), (page[2] * h).toInt(), (page[3] * h).toInt(), 225);
  for (final c in cols ?? [[text[0], text[1]]]) {
    var y = (text[2] * h).toInt();
    while (y + glyph < (text[3] * h).toInt()) {
      var x = (c[0] * w).toInt();
      while (x + glyph < (c[1] * w).toInt()) {
        final r = h32(x, y, seed);
        final gw = 4 + r % 5;
        if (r % 100 < 85) {
          fill(x, x + 2, y, y + glyph, 30);
          fill(x, x + gw, y, y + 2, 30);
          fill(x, x + gw, y + glyph - 2, y + glyph, 30);
        }
        x += gw + 3;
      }
      y += gap;
    }
  }
  if (glare != null) fill((glare[0] * w).toInt(), (glare[1] * w).toInt(), (glare[2] * h).toInt(), (glare[3] * h).toInt(), 255);
  return img;
}

Uint8List blurred(Uint8List g, int w, int h, int r) {
  final f = Float64List(w * h);
  for (var i = 0; i < w * h; i++) {
    f[i] = g[i].toDouble();
  }
  final b = gd.boxBlur(f, w, h, r);
  return Uint8List.fromList([for (final v in b) v.toInt()]);
}
'''

print("// ÜRETİLMİŞ DOSYA: python3 tools/kamera_zeka_uret.py <Windows klasörü> > test/kamera_zeka_test.dart")
print("// Windows programındaki kamera zekâsı (sk/guidance.py, sk/imaging.py, sk/framing.py, sk/say.py) ile telefonun özdeşliği.")
print("// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, unnecessary_cast")
print("import 'dart:typed_data';")
print("")
print("import 'package:egitim_asistani/sinav/exam_say.dart';")
print("import 'package:egitim_asistani/sinav/framing.dart' as fr;")
print("import 'package:egitim_asistani/sinav/guidance.dart' as gd;")
print("import 'package:egitim_asistani/sinav/imaging.dart' as imaging;")
print("import 'package:egitim_asistani/sinav/question_spotter.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print(DART_SYNTH)
print("void main() {")
print("  final images = <String, Uint8List>{")
for line in dart_cases:
    print(line)
print("    'duz': Uint8List(%d * %d)..fillRange(0, %d * %d, 128)," % (W, H, W, H))
print("  };")
print("  images['bulanik'] = blurred(images['orta']!, %d, %d, 2);" % (W, H))
for title, lines in (("piksel çözümlemesi, kâğıt kenarı ve yazı kutuları", pixels), ("öneri, konuşan yönlendirme, tarif ve kenarlar", advice),
                     ("karenin sorunu, hareket takibi ve deneme teşhisi", issue), ("yazı satırlarından kadraj notu, soru parçaları ve kapsam", framing),
                     ("yazı yönü", orientation), ("sayfa denetimi ve kamera ayarı cümleleri", say)):
    print("  test('%s', () {" % title)
    if lines is framing:
        for mi, (x0, x1, y0, y1, ei) in enumerate(METS):
            edart = "null" if ei is None else "gd.PageEdges([%s], 0.9, gd.bandInsets('normal'))" % ", ".join("(%r, %r)" % p for p in EDGES[ei])
            print("    final m%d = %s..edges = %s;" % (mi, met_dart(x0, x1, y0, y1), edart))
        print("    final ms = [%s];" % ", ".join("m%d" % i for i in range(len(METS))))
    for line in lines:
        print(line)
    print("  });")
print("}")
