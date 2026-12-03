"""Different ways of writing the same habit are saved under one name.

حفظ قرآن، قران، تلاوة، Quran ... are all "Quran" (shown as القرآن);
حديث، أحاديث، hadith ... are all "Hadith" (shown as الحديث).
Spelling differences don't matter: hamza, ـة/ـه, تشكيل, "ال", capital letters.
"""
import re

# Each group: the name it's saved under, then the words that mean it (already normalised).
GROUPS = [
    ("Quran", {"قران", "قرءان", "تلاوه", "تلاوت", "quran", "quraan", "koran", "tilawa", "tilawah"}),
    ("Hadith", {"حديث", "احاديث", "hadith", "hadiths", "ahadith", "hadeeth"}),
]

_MARKS = re.compile("[ً-ْٰـ]")          # تشكيل and tatweel
_LETTERS = str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ة": "ه", "ى": "ي", "ؤ": "و", "ئ": "ي"})


def _words(name):
    text = _MARKS.sub("", name or "").translate(_LETTERS).lower()
    text = re.sub(r"['’`ʼ]", "", text)                        # qur'an -> quran
    words = re.findall(r"\w+", text)
    return [w[2:] if w.startswith("ال") and len(w) > 4 else w for w in words]


# Islam and its practices: never a habit to leave, and no habit that means leaving them.
FAITH = {"اسلام", "مسلم", "دين", "ديني", "صلاه", "صلوات", "صوم", "صيام", "زكاه", "حج", "عمره", "ايمان", "الله", "رسول", "نبي", "islam", "muslim", "religion", "deen", "prayer", "prayers", "salah", "salat", "fasting", "zakat", "hajj", "umrah", "allah", "faith", "iman"}
LEAVE = {"ترك", "اترك", "تركت", "يترك", "هجر", "leave", "leaving", "quit", "quitting", "stop", "stopping", "abandon", "abandoning"}
APOSTASY = {"رده", "ارتداد", "مرتد", "الحاد", "apostasy", "apostate"}


def leaves_faith(name, leaving):
    """True for a habit that would mean leaving Islam, its practices, the Quran or hadith."""
    words = set(_words(name))
    sacred = bool(words & FAITH) or canonical(name) in ("Quran", "Hadith")
    return bool(words & APOSTASY) or (sacred and (leaving or bool(words & LEAVE)))


def canonical(name):
    """The shared name for this habit, or the name as typed if it's not one of the groups."""
    words = set(_words(name))
    for shared, aliases in GROUPS:
        if words & aliases:
            return shared
    return name
