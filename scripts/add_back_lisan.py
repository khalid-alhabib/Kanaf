"""
Add back roots the first build left out by mistake, without moving any existing day.

The first build (build_lisan.py) skipped any entry whose opening merely mentioned a listed word
("his wife", "his belly", ...), so 858 ordinary roots such as أسس and برد were lost. This brings back
every one that has a drawable tree (2+ words) and meanings, unless its very first sense is explicitly
sexual or about bodily waste. Crude senses are still never picked as a meaning or an example.
New roots get the days after the last one, so today's word and the words you've learned stay put.

Usage: python3 scripts/add_back_lisan.py path/to/db.sqlite
"""
import json, sqlite3, sys
from pathlib import Path

import build_lisan as B

# Explicit only: the broad list in build_lisan also catches ordinary words.
EXPLICIT = ["فرج المرأة", "ذكر الرجل", "الجماع", "جامعها", "نكحها", "الاست", "استها", "استه", "البظر", "الخصية",
            "الزنا", "الزانية", "القحبة", "اللواط", "الغائط", "الفسو", "الضراط", "السفاد", "المني", "يبول", "فساء"]


def main(source):
    out = Path(__file__).resolve().parent.parent / "ios/Kanaf/Resources/lisan.sqlite"
    db = sqlite3.connect(out)
    have = {r for (r,) in db.execute("SELECT root FROM roots")}
    next_day = db.execute("SELECT MAX(day) FROM roots").fetchone()[0] + 1
    lengths = sorted((len(t) for (t,) in db.execute("SELECT text FROM roots")), reverse=True)
    cutoff = lengths[2200]

    src = sqlite3.connect(source)
    modern = {B.key(w) for (w,) in src.execute("SELECT word FROM hanswehr WHERE is_root = 1")}
    rows = src.execute("SELECT word, meanings FROM lisanularab WHERE length(word) BETWEEN 2 AND 5 ORDER BY id").fetchall()
    added = no_tree = explicit = 0
    for root, text in rows:
        text = text.strip()
        if text.startswith(root + ":"):
            text = text[len(root) + 1:].strip()
        if root in have or not B.is_crude(root, text) or root in B.CRUDE_ROOTS:
            continue
        if any(w in B.bare(text[:220]) for w in EXPLICIT):
            explicit += 1
            continue
        tree = B.leaves(root, text)
        means = B.meanings(root, text)
        if len(tree) < 2 or not means:
            no_tree += 1
            continue
        db.execute("INSERT INTO roots (day, root, key, type, familiar, leaves, meanings, example, story, text)"
                   " VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                   (next_day, root, B.key(root), B.main_type(root, tree),
                    int(B.key(root) in modern and len(text) >= cutoff),
                    json.dumps(tree, ensure_ascii=False), json.dumps(means, ensure_ascii=False),
                    (lambda ex: json.dumps(ex, ensure_ascii=False) if ex else None)(B.example(root, text, tree)),
                    B.story(text), text))
        have.add(root); next_day += 1; added += 1
    db.commit()
    db.execute("VACUUM")
    print(added, "added;", no_tree, "without a tree left out;", explicit, "explicit left out; total",
          db.execute("SELECT COUNT(*) FROM roots").fetchone()[0], "->", round(out.stat().st_size / 1e6, 1), "MB")


if __name__ == "__main__":
    main(sys.argv[1])
