"""
Keep Kanaf clean: no sexual or adult words, no private parts, no bathroom words, no curses or insults,
anywhere in the dictionary the app ships. Ordinary body parts (belly, hand, head, heart, teeth...) stay.

Works on ios/Kanaf/Resources/lisan.sqlite in place, after build_lisan.py / add_back_lisan.py, and can be run
again safely. Every root keeps its day. What it does:
  - meanings, examples and stories that mention a blocked word are dropped;
  - leaves (the tree's words) that are blocked words are dropped;
  - in Ibn Manzur's full entry, each sentence or line of poetry with a blocked word is cut out
    (a cut line of poetry becomes empty, so prose and poetry still alternate).

Usage: python3 scripts/clean_lisan.py [path/to/lisan.sqlite]
"""
import json, re, sqlite3
from pathlib import Path

HARAKAT = re.compile(r"[ً-ْٰـ]")
LETTERS = str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ى": "ي", "ة": "ه"})

# Written plain: no tashkeel, ا for every alif, ه for ة. Matched anywhere inside the text.
BLOCKED = [
    # sexual and adult
    "فرج المراه", "فروج النساء", "ذكر الرجل", "متاع الرجل", "الجماع", "جامعها", "اذا جامع", "إذا جامع", "عند الجماع", "جامع امراته", "جماعها", "نكحها",
    "ينكح", "النيك", "ناكها", "الزنا", "زني بها", "الزاني", "الزانيه", "القحبه", "الفاجره", "العاهره", "اللواط",
    "اللوطي", "السحاق", "المساحقه", "السفاد", "سفدها", "المني", "الشهوه", "افتضها", "افتضاض", "البغاء", "الفاحشه",
    "خلا بها", "باشرها", "المباشره", "الحلمه",
    "غشيانها", "غشيها", "يغشاها", "وطئها", "لوطئها", "الوطء", "يطؤها", "يطوها", "الحيض", "حائض", "الفراش",
    "زوجها", "شبق", "الشبق", "الغلمه", "اغتلم",
    # private parts
    "العوره", "العورات", "البظر", "الاست", "استه", "استها", "الخصيه", "الخصيتين", "الخصيان", "الكمره", "الحشفه",
    "الفرج والدبر", "القبل والدبر", "حياء الناقه", "الركب",
    # bathroom
    "الغائط", "تغوط", "الضراط", "ضرط", "الفسو", "فسا", "فساء", "الخراء", "خرء", "البول", "يبول", "بال الرجل",
    "العذره", "الروث",
    # curses and insults
    "ابن الزانيه", "يا ابن الفاعله", "ابن الفاعله", "اللخناء", "ابن اللخناء", "المابون", "قبحه الله", "قبحها الله",
    "اخزاه الله", "لعنه الله", "يا ابن", "يا كلب", "يا حمار", "الديوث", "القواد",
]
# Too short to match inside other words safely; checked as whole words only.
BLOCKED_WORDS = {"فسا", "ضرط", "خرء", "استه", "استها", "ينكح", "الركب"}


def plain(text):
    return HARAKAT.sub("", text or "").translate(LETTERS)


def blocked(text):
    p = plain(text)
    words = set(re.findall(r"[ء-ي]+", p))
    return any(b in words if b in BLOCKED_WORDS else b in p for b in BLOCKED)


def clean_full_text(text):
    parts = text.split("|")
    out = []
    for i, part in enumerate(parts):
        if i % 2 == 1:                                   # a line of poetry: keep it whole or cut it whole
            out.append("" if blocked(part) else part)
        else:                                            # prose: cut only the sentences that need it
            pieces = re.split(r"(?<=[.؛])", part)
            out.append("".join(s for s in pieces if not blocked(s)))
    return "|".join(out)


def main(path=None):
    path = Path(path) if path else Path(__file__).resolve().parent.parent / "ios/Kanaf/Resources/lisan.sqlite"
    db = sqlite3.connect(path)
    changed = {"meanings": 0, "leaves": 0, "example": 0, "story": 0, "text": 0}
    for day, leaves, meanings, example, story, text in db.execute(
            "SELECT day, leaves, meanings, example, story, text FROM roots").fetchall():
        L = json.loads(leaves or "[]"); M = json.loads(meanings or "[]")
        L2 = [x for x in L if not blocked(x.get("w", "") if isinstance(x, dict) else str(x))]
        M2 = [m for m in M if not blocked(m.get("w", "") + " " + m.get("m", ""))]
        ex2 = None if example and blocked(example) else example
        st2 = None if story and blocked(story) else story
        tx2 = clean_full_text(text or "")
        for name, a, b in (("leaves", L, L2), ("meanings", M, M2), ("example", example, ex2),
                           ("story", story, st2), ("text", text, tx2)):
            if a != b:
                changed[name] += 1
        db.execute("UPDATE roots SET leaves=?, meanings=?, example=?, story=?, text=? WHERE day=?",
                   (json.dumps(L2, ensure_ascii=False), json.dumps(M2, ensure_ascii=False), ex2, st2, tx2, day))
    db.commit(); db.execute("VACUUM")
    print("roots changed, by field:", changed)
    # Check: nothing blocked is left anywhere.
    left = [r for (r, l, m, e, s, t) in db.execute("SELECT root, leaves, meanings, example, story, text FROM roots")
            if blocked(" ".join(x or "" for x in (l, m, e, s))) or any(blocked(p) for p in re.split(r"[|.؛]", t or ""))]
    print("roots with anything blocked left:", len(left))


if __name__ == "__main__":
    import sys
    main(sys.argv[1] if len(sys.argv) > 1 else None)
