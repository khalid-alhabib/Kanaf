"""
Add the root جنى (picking fruit) by hand. It is NOT from لسان العرب: the digitised copy we build from has
no جني entry, so its words and meanings here are ordinary Arabic usage written by us. The app marks it
as not from Lisan al-Arab (Lisan.notFromLisan) and hides "the full entry" link for it.
It takes the day after the last one, so today's word and the words you've learned stay put. Safe to run twice.

Usage: python3 scripts/add_jana.py
"""
import json, sqlite3
from pathlib import Path

ROOT, KEY = "جنى", "جني"
LEAVES = [
    {"w": "جَنَى", "t": "فعل ماضٍ"}, {"w": "يَجْنِي", "t": "فعل مضارع"}, {"w": "جَنْي", "t": "مصدر"},
    {"w": "جانٍ", "t": "اسم فاعل"}, {"w": "مَجْنِيّ", "t": "اسم مفعول"}, {"w": "جَنِيّ", "t": "صفة مشبهة"},
    {"w": "اجْتَنَى", "t": "فعل ماضٍ مزيد"}, {"w": "جَنًى", "t": "اسم"},
]
MEANINGS = [
    {"w": "جَنَى الثمرَ", "m": "قطفه وأخذه من شجره"},
    {"w": "الجَنَى", "m": "ما يُقطف من الثمر ما دام غضًّا"},
    {"w": "الجَنِيّ", "m": "الثمر الطريّ حين يُقطف"},
    {"w": "اجْتَنَى", "m": "جنى لنفسه"},
    {"w": "جَنَى ثمرةَ عمله", "m": "نال جزاء ما عمل"},
    {"w": "جَنَى عليه", "m": "أذنب ذنبًا يؤاخَذ به، ومنه الجِناية"},
]
EXAMPLE = {"text": "جَنَى فلانٌ الثمرَ: إذا قطفه من شجره", "kind": "يقال"}
NOTE = "هذا الجذر ليس من لسان العرب: أضفناه بأنفسنا، ومعانيه من الاستعمال العربي المعروف."


def main():
    db = sqlite3.connect(Path(__file__).resolve().parent.parent / "ios/Kanaf/Resources/lisan.sqlite")
    if db.execute("SELECT 1 FROM roots WHERE key = ?", (KEY,)).fetchone():
        print("جنى is already there"); return
    day = db.execute("SELECT MAX(day) FROM roots").fetchone()[0] + 1
    db.execute("INSERT INTO roots (day, root, key, type, familiar, leaves, meanings, example, story, text, gist)"
               " VALUES (?, ?, ?, 'فعل', 1, ?, ?, ?, NULL, ?, NULL)",
               (day, ROOT, KEY, json.dumps(LEAVES, ensure_ascii=False), json.dumps(MEANINGS, ensure_ascii=False),
                json.dumps(EXAMPLE, ensure_ascii=False), NOTE))
    db.commit()
    print(f"added جنى as day {day}")


if __name__ == "__main__":
    main()
