"""
Name the type of a derived word by its pattern (وزن): فَعَلَ is a past verb, مَفْعُول an object noun, and so on.
The root letters fill ف ع ل (and ل2 for four-letter roots); a word matches a pattern when its letters are the
same and none of its written vowels disagree with the pattern's.
"""
import re
from functools import lru_cache

MARKS = "ًٌٍَُِّْ"
HAMZAS = "أإآءؤئ"

# (pattern, type). Order matters: the first match wins when vowels don't decide.
TRI = [
    ("فَعَلَ", "فعل ماضٍ"), ("فَعِلَ", "فعل ماضٍ"), ("فَعُلَ", "فعل ماضٍ"),
    ("فَعَّلَ", "فعل ماضٍ مزيد"), ("أَفْعَلَ", "فعل ماضٍ مزيد"), ("فاعَلَ", "فعل ماضٍ مزيد"),
    ("تَفَعَّلَ", "فعل ماضٍ مزيد"), ("تَفاعَلَ", "فعل ماضٍ مزيد"), ("انْفَعَلَ", "فعل ماضٍ مزيد"),
    ("افْتَعَلَ", "فعل ماضٍ مزيد"), ("اسْتَفْعَلَ", "فعل ماضٍ مزيد"), ("افْعَلَّ", "فعل ماضٍ مزيد"),
    ("يَفْعُلُ", "فعل مضارع"), ("يَفْعِلُ", "فعل مضارع"), ("يَفْعَلُ", "فعل مضارع"), ("يُفَعِّلُ", "فعل مضارع"),
    ("يُفْعِلُ", "فعل مضارع"), ("يَتَفَعَّلُ", "فعل مضارع"), ("يَفْتَعِلُ", "فعل مضارع"), ("يَنْفَعِلُ", "فعل مضارع"),
    ("يَسْتَفْعِلُ", "فعل مضارع"), ("يُفاعِلُ", "فعل مضارع"), ("يَتَفاعَلُ", "فعل مضارع"),
    ("فاعِل", "اسم فاعل"), ("مُفْعِل", "اسم فاعل"), ("مُفَعِّل", "اسم فاعل"), ("مُفاعِل", "اسم فاعل"),
    ("مُتَفَعِّل", "اسم فاعل"), ("مُنْفَعِل", "اسم فاعل"), ("مُفْتَعِل", "اسم فاعل"), ("مُسْتَفْعِل", "اسم فاعل"),
    ("مَفْعُول", "اسم مفعول"), ("مُفْعَل", "اسم مفعول"), ("مُفَعَّل", "اسم مفعول"), ("مُفْتَعَل", "اسم مفعول"),
    ("مُسْتَفْعَل", "اسم مفعول"),
    ("تَفْعِيل", "مصدر"), ("إِفْعال", "مصدر"), ("مُفاعَلَة", "مصدر"), ("تَفَعُّل", "مصدر"), ("تَفاعُل", "مصدر"),
    ("انْفِعال", "مصدر"), ("افْتِعال", "مصدر"), ("اسْتِفْعال", "مصدر"), ("فُعُول", "مصدر"), ("فَعَلان", "مصدر"),
    ("فِعالَة", "مصدر"), ("فَعالَة", "مصدر"), ("فُعُولَة", "مصدر"), ("فُعْلان", "مصدر"),
    ("فَعّال", "صيغة مبالغة"), ("فَعُول", "صيغة مبالغة"), ("مِفْعال", "صيغة مبالغة"), ("فِعِّيل", "صيغة مبالغة"),
    ("فَعِيل", "صفة مشبهة"), ("فَعْلان", "صفة مشبهة"), ("أَفْعَل", "صفة أو اسم تفضيل"),
    ("أَفْعال", "جمع"), ("أَفْعِلَة", "جمع"), ("فُعَلاء", "جمع"), ("مَفاعِل", "جمع"), ("مَفاعِيل", "جمع"),
    ("فَواعِل", "جمع"), ("فُعّال", "جمع"), ("فُعَّل", "جمع"), ("فِعْلان", "جمع"), ("أَفْعُل", "جمع"),
    ("مَفْعَل", "اسم مكان أو زمان"), ("مَفْعِل", "اسم مكان أو زمان"), ("مَفْعَلَة", "اسم مكان"),
    ("مِفْعَل", "اسم آلة"), ("مِفْعَلَة", "اسم آلة"),
    ("فَعْلَة", "اسم مرّة"), ("فِعْلَة", "اسم هيئة"),
    ("فَعْل", "اسم أو مصدر"), ("فُعْل", "اسم أو مصدر"), ("فِعْل", "اسم أو مصدر"), ("فَعَل", "اسم"),
    ("فِعال", "اسم أو جمع"), ("فُعال", "اسم"),
]
QUAD = [
    ("فَعْلَلَ", "فعل ماضٍ"), ("تَفَعْلَلَ", "فعل ماضٍ مزيد"), ("يُفَعْلِلُ", "فعل مضارع"),
    ("فَعْلَلَة", "مصدر"), ("فِعْلال", "مصدر"), ("مُفَعْلِل", "اسم فاعل"), ("مُفَعْلَل", "اسم مفعول"),
    ("فَعالِل", "جمع"), ("فَعْلَل", "اسم"), ("فِعْلِل", "اسم"), ("فُعْلُل", "اسم"),
]
ORDER = ["فعل ماضٍ", "فعل مضارع", "مصدر", "فعل ماضٍ مزيد", "اسم فاعل", "اسم مفعول", "صيغة مبالغة",
         "صفة مشبهة", "صفة أو اسم تفضيل", "اسم مكان أو زمان", "اسم مكان", "اسم آلة", "اسم مرّة", "اسم هيئة",
         "جمع", "اسم أو مصدر", "اسم", "اسم أو جمع"]


def units(word):
    """[(letter, marks)]; every kind of hamza counts as one letter."""
    out = []
    for ch in word:
        if ch in MARKS:
            if out:
                out[-1][1].add(ch)
        elif "ء" <= ch <= "ي":
            out.append(["ء" if ch in HAMZAS else ("ا" if ch == "ى" else ch), set()])
    return out


def fill(pattern, root):
    slots = {"ف": 0, "ع": 1, "ل": 2}
    letters = list(root)
    out = []
    count_l = 0
    for ch in pattern:
        if ch in slots and ch in "فع":
            out.append(letters[slots[ch]])
        elif ch == "ل":
            # In four-letter patterns the first ل is the 3rd root letter and the second is the 4th.
            out.append(letters[2 + min(count_l, len(letters) - 3)])
            count_l += 1
        else:
            out.append(ch)
    return "".join(out)


def without_ending(word):
    """Drop a case ending or tanween: صَبْراً -> صَبْر, كَنَفٌ -> كَنَف."""
    word = re.sub("ًا$", "", word)
    word = re.sub("اً$", "", word)
    return re.sub(f"[ًٌٍُِ]+$", "", word)


def matches(word, pattern):
    a, b = units(word), units(pattern)
    if [x[0] for x in a] != [y[0] for y in b]:
        return -1
    score = 0
    for (_, wm), (_, pm) in zip(a, b):
        vw, vp = wm - {"ّ"}, pm - {"ّ"}
        if vw and vp and vw != vp:
            return -1
        if ("ّ" in wm) != ("ّ" in pm) and wm:   # shadda written but not in the pattern, or missing
            return -1
        score += len(wm & pm)
    return score


CLITIC_START = ["و", "ف", "ب", "ل", "ك"]
CLITIC_END = ["هما", "هم", "ها", "ه", "ك", "ني", "نا"]


def candidates(token):
    yield token
    letters = "".join(u[0] for u in units(token))
    for article in ("وال", "فال", "بال", "ال"):
        if letters.startswith(article) and len(letters) - len(article) >= 3:
            rest = token
            for _ in article:
                rest = rest.lstrip(MARKS)[1:]
            if rest[1:3].find("\u0651") >= 0:          # sun letter: الصَّبُور -> صَبُور
                rest = rest[0] + rest[1:3].replace("\u0651", "", 1) + rest[3:]
            yield rest
    for p in CLITIC_START:
        if token.startswith(p):
            rest = token[1:].lstrip(MARKS)
            yield rest
            for s in CLITIC_END:
                if units(rest) and "".join(u[0] for u in units(rest)).endswith(s):
                    yield re.sub(f"{s[-1]}[{MARKS}]*$", "", rest) if len(s) == 1 else rest
    for s in CLITIC_END:
        letters = "".join(u[0] for u in units(token))
        if letters.endswith(s) and len(letters) - len(s) >= 3:
            cut, n = token, len(s)
            while n:
                cut = cut.rstrip(MARKS)[:-1]
                n -= 1
            yield cut.rstrip(MARKS) if not cut.endswith(tuple(MARKS)) else cut


@lru_cache(maxsize=64)
def filled_patterns(root):
    patterns = TRI if len(root) == 3 else QUAD if len(root) == 4 else []
    return [(fill(p, root), kind, len(units(p)) > len(root)) for p, kind in patterns]


def classify(token, root):
    filled = filled_patterns(root)
    best = None
    for form in candidates(token):
        tanween = any(m in form for m in "\u064B\u064C\u064D")
        plain = without_ending(form)
        for pattern, kind, extra in filled:
            verb = kind.startswith("فعل")
            if verb and (tanween or form.endswith("ة")):
                continue                      # tanween and ة belong to nouns only
            f = form if verb else plain       # a verb must show its own last vowel
            score = matches(f, pattern)
            if score >= (1 if extra else 2) and (best is None or score > best[0]):
                best = (score, f, kind)
    return (best[1], best[2]) if best else None
