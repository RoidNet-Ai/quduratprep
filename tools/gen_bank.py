#!/usr/bin/env python3
"""Builds the question bank in assets/questions/.

Quantitative items are generated from parameterised templates: the answer is
computed, never typed, and each explanation is derived from the same numbers
that produced the question. Verbal items are written by hand in
tools/verbal_data.py.

Run:  python3 tools/gen_bank.py
"""
import json
import math
import os
import random
import sys
from fractions import Fraction

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)

from verbal_data import VERBAL  # noqa: E402


def item(track, section, qtype, difficulty, prompt, options, answer, explanation, passage=None):
    assert len(options) == 4, prompt
    assert len(set(options)) == 4, "duplicate option: " + prompt
    assert 0 <= answer < 4, prompt
    assert explanation.strip(), prompt
    d = {
        "track": track,
        "section": section,
        "type": qtype,
        "difficulty": difficulty,
        "prompt": prompt,
        "options": options,
        "answer": answer,
        "explanation": explanation,
    }
    if passage:
        d["passage"] = passage
    return d


def build(prompt, correct, wrongs, explanation, qtype, difficulty):
    """Puts the correct value among three wrong ones in a shuffled order.

    A wrong option that collides with the answer (or with another wrong one)
    is nudged until it is distinct, so a template can never ship a question
    with two identical options.
    """
    def bump(v):
        try:
            return str(int(float(v)) + 1)
        except ValueError:
            return v + "أ"

    correct = str(correct)
    fixed = []
    for w in wrongs:
        w = str(w)
        while w == correct or w in fixed:
            w = bump(w)
        fixed.append(w)
    opts = [correct] + fixed
    rnd = random.Random(prompt)
    rnd.shuffle(opts)
    return item("t", "quant", qtype, difficulty, prompt, opts, opts.index(correct), explanation)


def t_pct_of(r):
    p = r.choice([5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80])
    n = r.randrange(40, 1000, 20)
    ans = p * n // 100
    if ans * 100 != p * n:
        return None
    wrongs = [ans + p, max(1, ans - p), n - ans if n - ans != ans else ans + 10]
    return ("ما قيمة %d%% من %d؟" % (p, n), ans, wrongs,
            "%d%% من %d = (%d ÷ 100) × %d = %d." % (p, n, p, n, ans),
            1 if p in (5, 10, 20, 50) else 2)


def t_base_from_pct(r):
    p = r.choice([10, 15, 20, 25, 30, 40, 50, 60, 75, 80])
    ans = r.randrange(100, 600, 5)
    v = p * ans // 100
    if v * 100 != p * ans:
        return None
    wrongs = [ans + p, ans - p, v + ans // 2]
    return ("إذا كان %d%% من عدد يساوي %d، فما العدد؟" % (p, v), ans, wrongs,
            "العدد = (%d × 100) ÷ %d = %d." % (v, p, ans), 2)


def t_pct_change(r):
    a = r.randrange(40, 500, 10)
    pct = r.choice([10, 20, 25, 30, 40, 50, -10, -20, -25, -30, -40])
    b = a + a * pct // 100
    ch = abs(b - a) * 100 // a
    if ch * a != abs(b - a) * 100:
        return None
    word = "الزيادة" if b > a else "الانخفاض"
    wrongs = [ch + 5, max(1, ch - 5), 100 - ch]
    return ("تغيّر سعر سلعة من %d ريالاً إلى %d ريالاً. ما نسبة %s؟" % (a, b, word), "%d%%" % ch,
            ["%d%%" % w for w in wrongs],
            "مقدار التغير = %d، والنسبة = (%d ÷ %d) × 100 = %d%%." % (abs(b - a), abs(b - a), a, ch), 2)


def t_ratio(r):
    x, y = r.choice([(1, 2), (2, 3), (3, 4), (3, 5), (4, 5), (5, 7), (2, 5), (5, 3), (7, 9), (4, 7), (5, 8), (3, 7)])
    k = r.randrange(2, 26)
    girls = y * k
    ans = x * k
    wrongs = [x * (k + 1), (y * k) // 2 if (y * k) % 2 == 0 else ans + y, ans + x]
    return ("نسبة عدد الأولاد إلى البنات في صف هي %d : %d، وعدد البنات %d. كم عدد الأولاد؟" % (x, y, girls), ans, wrongs,
            "قيمة الجزء الواحد = %d ÷ %d = %d، وعدد الأولاد = %d × %d = %d." % (girls, y, k, x, k, ans), 2)


def t_avg_consecutive(r):
    m = r.randrange(8, 80)
    ans = m + 2
    wrongs = [m, m + 1, m + 3]
    return ("متوسط خمسة أعداد صحيحة متتالية هو %d. ما أكبر هذه الأعداد؟" % m, ans, wrongs,
            "الأعداد هي %d و%d و%d و%d و%d، وأكبرها %d." % (m - 2, m - 1, m, m + 1, m + 2, m + 2), 2)


def t_speed(r):
    v = r.randrange(30, 140, 5)
    t = r.randrange(2, 10)
    d = v * t
    wrongs = [v + t, d // (t + 1) if t > 1 else v * 2, d // 2]
    return ("قطع سائق مسافة %d كيلومتراً في %d ساعات. ما معدل سرعته بالكيلومتر في الساعة؟" % (d, t), v, wrongs,
            "السرعة = المسافة ÷ الزمن = %d ÷ %d = %d كم/ساعة." % (d, t, v), 1)


def t_work(r):
    a, b = r.choice([(6, 3), (12, 4), (10, 15), (20, 5), (8, 8), (9, 18), (15, 10), (24, 8), (30, 20), (4, 12)])
    m = r.randrange(1, 6)
    a, b = a * m, b * m
    ans = Fraction(a * b, a + b)
    if ans.denominator != 1:
        return None
    ans = int(ans)
    wrongs = [a + b, max(1, ans - 1), ans + 1]
    return ("ينهي عامل العمل في %d ساعات، وينهيه عامل آخر في %d ساعات. كم ساعة يحتاجان لإنجازه إذا عملا معاً؟" % (a, b), ans, wrongs,
            "في ساعة ينجز الأول 1/%d من العمل والثاني 1/%d، ومجموعهما 1/%d، فيحتاجان %d ساعات." % (a, b, ans, ans), 3)


def t_linear(r):
    a = r.randrange(2, 13)
    x = r.randrange(2, 16)
    b = r.randrange(2, 30)
    c = a * x + b
    wrongs = [x + 1, x - 1, (c - b) // (a + 1) if a > 1 else x + 3]
    return ("إذا كان %dس + %d = %d، فما قيمة س؟" % (a, b, c), x, wrongs,
            "%dس = %d − %d = %d، إذن س = %d ÷ %d = %d." % (a, c, b, c - b, c - b, a, x), 2)


def t_rect(r):
    l = r.randrange(4, 31)
    w = r.randrange(3, 26)
    ans = l * w
    wrongs = [2 * (l + w), l + w, ans + l]
    return ("مستطيل طوله %d سم وعرضه %d سم. ما مساحته بالسنتيمتر المربع؟" % (l, w), ans, wrongs,
            "المساحة = الطول × العرض = %d × %d = %d سم²." % (l, w, ans), 1)


def t_triangle(r):
    a = r.randrange(25, 90, 5)
    b = r.randrange(25, 150 - a, 5)
    ans = 180 - a - b
    wrongs = [ans + 10, 180 - a, 90 - ans if ans < 90 else ans - 10]
    return ("في مثلث قياس زاويتين %d° و%d°. ما قياس الزاوية الثالثة؟" % (a, b), "%d°" % ans,
            ["%d°" % w for w in wrongs],
            "مجموع زوايا المثلث 180°، إذن الزاوية الثالثة = 180 − %d − %d = %d°." % (a, b, ans), 1)


def t_circle(r):
    rad = r.choice([1.4, 2.8, 3.5, 4.2, 5.6, 7, 8.4, 9.8, 10.5, 12.6, 14, 17.5, 21, 28])
    ans = 2 * Fraction(22, 7) * Fraction(str(rad))
    area = Fraction(22, 7) * Fraction(str(rad)) ** 2
    def fmt(f):
        return str(f.numerator) if f.denominator == 1 else round(float(f), 2)
    wrongs = [fmt(area), fmt(ans * 2), str(rad * 2)]
    return ("دائرة نصف قطرها %s سم. ما محيطها بالسنتيمتر؟ (استخدم ط ≈ 22/7)" % rad, fmt(ans), wrongs,
            "المحيط = 2 × (22/7) × %s = %s سم." % (rad, fmt(ans)), 2)


def t_compare(r):
    f1, f2 = r.choice([((2, 3), (3, 4)), ((3, 5), (2, 3)), ((5, 8), (3, 5)), ((1, 2), (2, 5)),
                       ((4, 7), (3, 5)), ((7, 10), (2, 3)), ((5, 6), (7, 9)), ((3, 8), (2, 5))])
    n1 = r.randrange(40, 260, 10)
    n2 = r.randrange(40, 260, 10)
    v1 = Fraction(n1 * f1[0], f1[1])
    v2 = Fraction(n2 * f2[0], f2[1])
    if v1.denominator != 1 or v2.denominator != 1:
        return None
    v1, v2 = int(v1), int(v2)
    if v1 > v2:
        ans, why = "الكمية (أ) أكبر", "%d أكبر من %d" % (v1, v2)
    elif v2 > v1:
        ans, why = "الكمية (ب) أكبر", "%d أكبر من %d" % (v2, v1)
    else:
        ans, why = "الكميتان متساويتان", "كلتاهما تساوي %d" % v1
    opts = ["الكمية (أ) أكبر", "الكمية (ب) أكبر", "الكميتان متساويتان", "لا يمكن التحديد من المعطيات"]
    return ("قارن بين الكميتين:\n(أ) %d/%d من %d\n(ب) %d/%d من %d" % (f1[0], f1[1], n1, f2[0], f2[1], n2),
            ans, [o for o in opts if o != ans],
            "(أ) = %d، (ب) = %d، إذن %s." % (v1, v2, why), 2)


def t_sequence(r):
    a = r.randrange(2, 20)
    d = r.randrange(2, 12)
    n = r.randrange(4, 9)
    seq = [a + i * d for i in range(n)]
    ans = a + n * d
    wrongs = [ans + d, ans - 1, seq[-1] * 2]
    shown = "، ".join(str(x) for x in seq)
    return ("ما العدد التالي في المتتابعة: %s، ...؟" % shown, ans, wrongs,
            "المتتابعة حسابية بفرق ثابت %d، فالعدد التالي = %d + %d = %d." % (d, seq[-1], d, ans), 2)


def t_fraction_of(r):
    den = r.choice([2, 3, 4, 5, 6, 7, 8, 9])
    num = r.randrange(1, den)
    base = r.randrange(5, 40) * den
    ans = base * num // den
    if ans * den != base * num:
        return None
    wrongs = [base // den, base - ans, ans + base // den]
    return ("ما قيمة %d/%d من %d؟" % (num, den, base), ans, wrongs,
            "%d ÷ %d = %d، ثم %d × %d = %d." % (base, den, base // den, base // den, num, ans), 1)


def _factors(n):
    out, d = [], 2
    while d * d <= n:
        while n % d == 0:
            out.append(str(d))
            n //= d
        d += 1
    if n > 1:
        out.append(str(n))
    return out


def t_lcm(r):
    a, b = r.choice([(6, 8), (9, 12), (10, 15), (8, 12), (14, 21), (12, 18), (15, 20), (16, 24)])
    m = r.randrange(1, 4)
    a, b = a * m, b * m
    ans = a * b // math.gcd(a, b)
    g = math.gcd(a, b)
    wrongs = [a * b, g, ans // 2]
    return ("ما المضاعف المشترك الأصغر للعددين %d و%d؟" % (a, b), ans, wrongs,
            "التحليل: %d = %s و%d = %s، والمضاعف المشترك الأصغر = %d." % (
                a, " × ".join(_factors(a)), b, " × ".join(_factors(b)), ans), 3)


def t_exponent(r):
    base = r.choice([2, 3, 4, 5, 10])
    a = r.randrange(2, 9)
    b = r.randrange(1, 6)
    c = r.randrange(1, a + b)
    ans = base ** (a + b - c)
    wrongs = [base ** (a + b), base ** (a + b - c + 1), a + b - c]
    return ("ما قيمة %d^%d × %d^%d ÷ %d^%d؟" % (base, a, base, b, base, c), ans, wrongs,
            "نجمع الأسس عند الضرب ونطرح عند القسمة: %d^(%d + %d − %d) = %d^%d = %d." % (
                base, a, b, c, base, a + b - c, ans), 3)


def t_convert(r):
    m = r.randrange(1, 26)
    ans = m * 100
    wrongs = [ans * 10, ans // 10, ans + 100]
    return ("كم سنتيمتراً في %d متر؟" % m, ans, wrongs,
            "المتر = 100 سنتيمتر، إذن %d × 100 = %d سم." % (m, ans), 1)


def t_age(r):
    k = r.choice([2, 3, 4, 5])
    s = r.randrange(3, 25)
    f = r.randrange(s * 2, s * 6 + 30)
    num = k * s - f
    den = 1 - k
    if num % den != 0:
        return None
    ans = num // den
    if ans <= 0:
        return None
    wrongs = [ans + 2, ans + 4, max(1, ans - 2)]
    return ("عمر أب %d سنة وعمر ابنه %d سنة. بعد كم سنة يصبح عمر الأب %d أضعاف عمر ابنه؟" % (f, s, k), ans, wrongs,
            "بعد س سنة: %d + س = %d × (%d + س)، وبحل المعادلة س = %d." % (f, k, s, ans), 3)


def t_workers(r):
    w1 = r.randrange(2, 15)
    d1 = r.randrange(3, 25)
    w2 = r.randrange(2, 30)
    ans = w1 * d1 // w2
    if ans * w2 != w1 * d1:
        return None
    wrongs = [ans + 1, ans * 2, w2 - w1]
    return ("ينجز %d عمال عملاً في %d أيام. كم يوماً يحتاج %d عاملاً لإنجاز العمل نفسه بمعدل العمل ذاته؟" % (w1, d1, w2), ans, wrongs,
            "العمل = %d × %d = %d يوم عمل، وبقسمته على %d عمال نحصل على %d أيام." % (w1, d1, w1 * d1, w2, ans), 3)


def t_data_table(r):
    months = ["محرم", "صفر", "ربيع أول", "ربيع آخر", "جمادى أول"]
    vals = r.sample(range(20, 95, 5), 5)
    table = "\n".join("%s: %d" % (m, v) for m, v in zip(months, vals))
    passage = "مبيعات متجر خلال خمسة أشهر (بالوحدة):\n" + table
    total = sum(vals)
    kind = r.choice(["total", "avg", "max"])
    if kind == "total":
        ans = total
        q = "كم مجموع المبيعات في الأشهر الخمسة؟"
        why = "المجموع = " + " + ".join(str(v) for v in vals) + " = %d." % total
        opts = [str(ans), str(ans + 5), str(ans - 10), str(ans * 2)]
    elif kind == "avg":
        if total % 5:
            return None
        ans = total // 5
        q = "ما متوسط المبيعات الشهرية؟"
        why = "المجموع %d ÷ 5 = %d." % (total, ans)
        opts = [str(ans), str(ans + 5), str(ans - 5), str(ans + 10)]
    else:
        ans = max(vals)
        q = "في أي شهر كانت المبيعات أعلى؟"
        correct = months[vals.index(ans)]
        why = "أعلى قيمة هي %d وهي لشهر %s." % (ans, correct)
        opts = months[:4]
        if correct not in opts:
            return None
        opts = [correct] + [m for m in opts if m != correct]
    if len(set(opts)) != 4:
        return None
    r.shuffle(opts)
    return item("t", "quant", "data", 2, q, opts, opts.index(str(ans) if kind != "max" else correct), why, passage)


TEMPLATES = [
    (t_pct_of, 40), (t_base_from_pct, 34), (t_pct_change, 34), (t_ratio, 34),
    (t_avg_consecutive, 34), (t_speed, 40), (t_work, 24), (t_linear, 40),
    (t_rect, 34), (t_triangle, 34), (t_circle, 22), (t_compare, 40),
    (t_sequence, 34), (t_fraction_of, 34), (t_lcm, 20), (t_exponent, 26),
    (t_convert, 20), (t_age, 22), (t_workers, 24), (t_data_table, 30),
]


# No single archetype may dominate the bank: the cap is enforced here and by
# a test in test/data_test.dart, so the bank grows by archetypes, not numbers.
ARCHETYPE_CAP = 24


def quant_for(track, mult):
    out, seen = [], set()
    for fn, n in TEMPLATES:
        n = min(n, ARCHETYPE_CAP)
        made, tries = 0, 0
        while made < int(n * mult) and tries < 500:
            tries += 1
            r = random.Random("%s-%s-%d" % (track, fn.__name__, tries))
            res = fn(r)
            if not res:
                continue
            if isinstance(res, dict):
                d = res
                if d["prompt"] in seen:
                    continue
                seen.add(d["prompt"])
                d["track"] = track
                out.append(d)
                made += 1
                continue
            prompt, correct, wrongs, why, diff = res
            if prompt in seen:
                continue
            seen.add(prompt)
            d = build(prompt, correct, wrongs, why, fn.__name__[2:], diff if mult == 1 else min(3, diff + 1))
            d["track"] = track
            out.append(d)
            made += 1
    return out


def main():
    bank = {
        "general": {"quant": quant_for("general", 1.0), "verbal": []},
        "graduates": {"quant": quant_for("graduates", 0.45), "verbal": []},
    }
    for track, sections in VERBAL.items():
        bank[track]["verbal"] = sections
    os.makedirs(os.path.join(ROOT, "assets", "questions"), exist_ok=True)
    total = 0
    for track, parts in bank.items():
        for section in ("verbal", "quant"):
            items = parts[section]
            for i, d in enumerate(items, 1):
                d["id"] = "q-%s-%s-%04d" % (track[:3], section[:4], i)
                d["track"] = track
                d["section"] = section
            path = os.path.join(ROOT, "assets", "questions", "%s_%s.json" % (track, section))
            with open(path, "w", encoding="utf-8") as f:
                json.dump({"track": track, "section": section, "items": items}, f, ensure_ascii=False, indent=1)
            print("%-12s %-6s %4d  -> %s" % (track, section, len(items), os.path.basename(path)))
            total += len(items)
    print("total", total)


if __name__ == "__main__":
    main()
