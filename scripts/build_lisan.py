"""
Build ios/Kanaf/Resources/lisan.sqlite: every entry of لسان العرب, for the app's word of the day.

Source: Lisan al-Arab by Ibn Manzur (d. 1311, public domain), as digitised in the wizsk/arabic_lexicons
project (https://github.com/wizsk/arabic_lexicons, assets/data/db/db.sqlite.zip). The same file's Hans Wehr
table (a dictionary of modern written Arabic) is used only to tell familiar roots from rare ones.

For each root it stores:
  leaves   - words from inside the entry built on the root, each with its type (from awzan.py)
  meanings - "headword: meaning" lines Ibn Manzur gives inside the entry, so one word shows its many senses
  familiar - 1 for roots in everyday use, 0 for rare ones; the days alternate between the two
Usage: python3 scripts/build_lisan.py path/to/db.sqlite
"""
import json, random, re, sqlite3, sys
from pathlib import Path

import awzan

HARAKAT = re.compile(r"[ً-ْٰـ]")
WORD = re.compile(r"[ء-يً-ْٰ]+")
MEANING = re.compile(r"(?:^|[.؛]\s*|\|)\s*((?:و|ف)?[ء-يً-ْ\s]{2,24}?):\s*([^.:|؛]{6,150})(?=[.؛|]|$)")


def bare(text):
    return HARAKAT.sub("", text)


def key(text):
    return re.sub("[أإآ]", "ا", bare(text)).replace("ى", "ي")


def leaves(root, text, limit=60, per_kind=10):
    """Up to `limit` words of different types (two at most of one type), in the entry's order."""
    found, per_type, seen = [], {}, set()
    strong = [c for c in bare(root) if c not in "اويىءأإآؤئ"]
    tried = set()
    for token in WORD.findall(text[:30000].replace("|", " ")):
        if token in tried or len(HARAKAT.findall(token)) < 2 or not awzan_letters(bare(token), strong):
            continue
        tried.add(token)
        hit = awzan.classify(token, root)
        if not hit:
            continue
        word, kind = hit
        plain = bare(word)
        if plain in seen or per_type.get(kind, 0) >= per_kind:
            continue
        seen.add(plain)
        per_type[kind] = per_type.get(kind, 0) + 1
        found.append({"w": word, "t": kind})
    found.sort(key=lambda leaf: awzan.ORDER.index(leaf["t"]) if leaf["t"] in awzan.ORDER else 99)
    found = found[:limit]
    # The tree shows 8: as many different types as possible, the first of each, then the rest.
    firsts, rest, kinds = [], [], set()
    for leaf in found:
        (rest if leaf["t"] in kinds else firsts).append(leaf)
        kinds.add(leaf["t"])
    return firsts + rest


def meanings(root, text, limit=8):
    """Ibn Manzur's own definitions inside the entry: والكَنَفُ: الجانبُ والناحية."""
    root_letters = [c for c in bare(root) if c not in "اويىءأإآؤئ"]
    out, seen = [], set()
    for head, gloss in MEANING.findall(text[:12000]):
        head, gloss = head.strip(), gloss.strip(" ،")
        plain = bare(head)
        if " " in plain.strip() and len(plain.split()) > 2:
            continue
        if not awzan_letters(plain, root_letters) or "قال" in plain or "ابن" in plain or "حديث" in plain:
            continue
        if plain in seen or len(gloss.split()) < 2 or crude_meaning(gloss) or "الحديث" in bare(gloss):
            continue
        seen.add(plain)
        out.append({"w": head.lstrip("وف") if len(bare(head)) > 3 else head, "m": gloss})
        if len(out) == limit:
            break
    return out


def awzan_letters(word, letters):
    i = 0
    for ch in word:
        if i < len(letters) and ch == letters[i]:
            i += 1
    return i == len(letters)


# Kanaf shows meaningful words only: entries whose main sense is crude, sexual or an insult are left out.
CRUDE_ROOTS = {"نيك", "قحب", "عهر", "بظر", "ضرط", "فسا", "فسو", "خرأ", "خرا", "زنى", "زني", "زنا", "شرمط", "عرص",
               "لوط", "كسس", "سفد", "غلم", "جمع", "بضع", "دبر", "سته", "استه", "خصي", "شتم", "قذف", "فحش", "بول",
               "غوط", "عذر", "حيض", "ضرس", "رفث", "نكح", "فرج", "ذكر"}
CRUDE_WORDS = ["فرج المرأة", "ذكر الرجل", "الجماع", "جامعها", "نكحها", "الاست", "استها", "استه", "الدبر", "البظر",
               "الخصية", "الزنا", "الزانية", "الفاجرة", "القحبة", "اللواط", "الشتم", "يشتم", "شتمه", "سبه",
               "الفحش", "الغائط", "الحيض", "البول", "الفسو", "الضراط", "السفاد", "المني", "العورة", "الفاحشة",
               "حاجته", "هوى له", "امرأته", "بطنه", "يبول", "فساء"]
# Roots above that also have a clean everyday meaning come back: ذكر (remembrance), فرج (relief), جمع (gathering),
# دبر (planning), عذر (excuse), بضع (a few), ضرس (molar). Their crude senses are never picked as meanings.
CLEAN_AGAIN = {"ذكر", "فرج", "جمع", "دبر", "عذر", "بضع", "ضرس"}
PARTICLES = {"في", "من", "الى", "على", "عن", "لن", "لم", "ان", "لا", "ما", "هل", "بل", "قد", "ثم", "او", "لكن",
             "كي", "حتى", "اذا", "لو", "ليت", "لعل", "رب", "منذ", "مذ", "كلا", "نعم", "بلى", "اي", "يا", "لدى", "عسى"}


def is_crude(root, text):
    if root in CLEAN_AGAIN:
        return False
    head = bare(text[:900])
    return root in CRUDE_ROOTS or any(w in head for w in CRUDE_WORDS)


def crude_meaning(gloss):
    plain = bare(gloss)
    return any(w in plain for w in CRUDE_WORDS)


SAYING = re.compile(r"(?:يُ?قَالُ|ويُ?قَالُ|وتَقُولُ|تَقُولُ)[^:.]{0,20}:\s*([^.؛:|]{12,140})")


def example(root, text, tree):
    """A real use of the word from the entry: an «يُقال» phrase, else a line of poetry with the word in it."""
    head = text[:12000]
    letters = [c for c in bare(root) if c not in "اويىءأإآؤئ"]
    for m in SAYING.finditer(head):
        line = m.group(1).strip(" ،")
        if awzan_letters(bare(line), letters) and not crude_meaning(line):
            return {"text": line, "kind": "يقال"}
    words = {bare(l["w"]) for l in tree}
    parts = head.split("|")
    for i in range(1, len(parts)):
        line = parts[i].split(".")[0].strip()
        plain = bare(line)
        if 15 <= len(plain) <= 90 and any(w in plain for w in words) and not crude_meaning(line):
            return {"text": line, "kind": "شعر", "by": poet_before(parts[i - 1])}
    return None


POET = re.compile(r"قَ?الَ?\s+([^:؛.|]{2,40}?)\s*(?:يَصِفُ[^:]*)?:\s*$")


def poet_before(text):
    """Who Ibn Manzur says spoke the line; «مجهول» when he only writes «قال الشاعر» or gives no name."""
    m = POET.search(text.strip()[-80:])
    if not m:
        return "مجهول"
    name = m.group(1).strip()
    plain = bare(name)
    if any(w in plain for w in ("الشاعر", "الراجز", "الآخر", "الاخر", "آخر", "اخر", "بعضهم", "رجل", "الأعرابي")):
        return "مجهول"
    return name


def loose(word):
    """A regex for `word` that allows harakat between letters and any kind of alef."""
    out = []
    for ch in word:
        out.append("[اأإآ]" if ch in "اأإآ" else re.escape(ch))
    return "[\u064B-\u0652\u0670]*".join(out) + "[\u064B-\u0652\u0670]*"


STORY = re.compile("(?:" + "|".join(loose(w) for w in ("وأصل ذلك", "وأصل هذا", "وأصله", "وأصل المثل", "وأصل هذا المثل")) +
                   ")\\s*([أا][\u064B-\u0652]*ن[\u064B-\u0652]*[^.|]{20,260})")


def story(text):
    """How a word or saying came to be, in Ibn Manzur's words (وأَصلُه...). Its chain is not checked."""
    m = STORY.search(text[:20000])
    if not m:
        return None
    line = m.group(1).strip(" ،:")
    return None if crude_meaning(line) else line


def main_type(root, leaves):
    """فعل، اسم or حرف, for the word at the top of the tree."""
    if key(root) in PARTICLES:
        return "حرف"
    return "فعل" if any(l["t"].startswith("فعل") for l in leaves) else "اسم"


def main(source):
    src = sqlite3.connect(source)
    rows = src.execute(
        "SELECT word, meanings FROM lisanularab WHERE length(word) BETWEEN 2 AND 5 ORDER BY id").fetchall()
    modern = {key(w) for (w,) in src.execute("SELECT word FROM hanswehr WHERE is_root = 1")}

    entries, skipped = [], 0
    for n, (root, text) in enumerate(rows):
        text = text.strip()
        if text.startswith(root + ":"):
            text = text[len(root) + 1:].strip()
        if is_crude(root, text):
            skipped += 1
            continue
        tree = leaves(root, text)
        entries.append({"root": root, "text": text, "leaves": tree, "meanings": meanings(root, text),
                        "type": main_type(root, tree), "example": example(root, text, tree),
                        "story": story(text)})
        if n % 1000 == 0:
            print(n, "...", flush=True)
    print(skipped, "crude entries left out")

    # Familiar: a root of modern Arabic with one of the longer entries (long entries are the words people use).
    lengths = sorted((len(e["text"]) for e in entries), reverse=True)
    cutoff = lengths[2200]
    for e in entries:
        e["familiar"] = int(key(e["root"]) in modern and len(e["text"]) >= cutoff)

    # Day order: familiar and rare take turns; كنف opens. Every root gets its day (about 25 years).
    rng = random.Random(1311)
    usable = [i for i, e in enumerate(entries) if len(e["leaves"]) >= 2 and e["meanings"]]
    usable_set = set(usable)
    rest = [i for i in range(len(entries)) if i not in usable_set]
    familiar = [i for i in usable if entries[i]["familiar"]]
    rare = [i for i in usable if not entries[i]["familiar"]]
    rng.shuffle(familiar); rng.shuffle(rare); rng.shuffle(rest)
    order = []
    while familiar or rare:
        if familiar: order.append(familiar.pop())
        if rare: order.append(rare.pop())
    order += rest
    first = next(i for i, e in enumerate(entries) if e["root"] == "كنف")
    order.remove(first); order.insert(0, first)

    out = Path(__file__).resolve().parent.parent / "ios/Kanaf/Resources/lisan.sqlite"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.unlink(missing_ok=True)
    db = sqlite3.connect(out)
    db.execute("CREATE TABLE roots (day INTEGER PRIMARY KEY, root TEXT, key TEXT, type TEXT, familiar INTEGER,"
               " leaves TEXT, meanings TEXT, example TEXT, story TEXT, text TEXT)")
    for day, i in enumerate(order):
        e = entries[i]
        db.execute("INSERT INTO roots VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                   (day, e["root"], key(e["root"]), e["type"], e["familiar"],
                    json.dumps(e["leaves"], ensure_ascii=False), json.dumps(e["meanings"], ensure_ascii=False),
                    json.dumps(e["example"], ensure_ascii=False) if e["example"] else None, e["story"], e["text"]))
    db.execute("CREATE INDEX roots_key ON roots (key)")
    db.commit(); db.execute("VACUUM")
    print(len(entries), "roots;", len(usable), "with a full tree and meanings;",
          sum(e["familiar"] for e in entries), "familiar ->", round(out.stat().st_size / 1e6, 1), "MB")


if __name__ == "__main__":
    main(sys.argv[1])
