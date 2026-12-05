"""
Verses of Arabic poetry that go out with Kanaf's notifications.

Every notification carries one بيت. Some moments get a fitting theme:
  "effort"  - nudges and reminders: the climb is worth it
  "clean"   - a private "stayed clean" day: leaving a habit behind
  "pride"   - a new log or a streak: honour and high aims
The iPhone app keeps the same list (ios/Kanaf/Core/Poetry.swift).
"""
import random

VERSES = [
    # المتنبي
    {"first": "على قدر أهل العزم تأتي العزائم", "second": "وتأتي على قدر الكرام المكارم", "poet": "المتنبي", "theme": "pride"},
    {"first": "إذا غامرتَ في شرفٍ مرومِ", "second": "فلا تقنع بما دون النجومِ", "poet": "المتنبي", "theme": "effort"},
    {"first": "وإذا كانت النفوس كبارًا", "second": "تعبت في مرادها الأجسامُ", "poet": "المتنبي", "theme": "effort"},
    {"first": "لولا المشقة ساد الناس كلهمُ", "second": "الجود يُفقر والإقدام قتّالُ", "poet": "المتنبي", "theme": "effort"},
    {"first": "ولم أرَ في عيوب الناس عيبًا", "second": "كنقص القادرين على التمامِ", "poet": "المتنبي", "theme": "effort"},
    {"first": "الخيل والليل والبيداء تعرفني", "second": "والسيف والرمح والقرطاس والقلمُ", "poet": "المتنبي", "theme": "pride"},
    # أبو فراس الحمداني
    {"first": "سيذكرني قومي إذا جدّ جدّهم", "second": "وفي الليلة الظلماء يُفتقد البدرُ", "poet": "أبو فراس الحمداني", "theme": "pride"},
    {"first": "تهون علينا في المعالي نفوسنا", "second": "ومن خطب الحسناء لم يُغلها المهرُ", "poet": "أبو فراس الحمداني", "theme": "effort"},
    {"first": "ونحن أناسٌ لا توسّط عندنا", "second": "لنا الصدر دون العالمين أو القبرُ", "poet": "أبو فراس الحمداني", "theme": "pride"},
    # يُنسب إلى الإمام الشافعي (ديوانه جُمع بعده)
    {"first": "بقدر الكدّ تُكتسب المعالي", "second": "ومن طلب العلا سهر الليالي", "poet": "يُنسب إلى الإمام الشافعي", "theme": "effort"},
    {"first": "ومن رام العلا من غير كدٍّ", "second": "أضاع العمر في طلب المحالِ", "poet": "يُنسب إلى الإمام الشافعي", "theme": "effort"},
    {"first": "شكوت إلى وكيعٍ سوء حفظي", "second": "فأرشدني إلى ترك المعاصي", "poet": "يُنسب إلى الإمام الشافعي", "theme": "clean"},
    {"first": "ما حكّ جلدك مثلُ ظفرك", "second": "فتولَّ أنت جميع أمرك", "poet": "يُنسب إلى الإمام الشافعي", "theme": "effort"},
    {"first": "دع الأيام تفعل ما تشاء", "second": "وطب نفسًا إذا حكم القضاءُ", "poet": "يُنسب إلى الإمام الشافعي", "theme": "clean"},
    # أبو القاسم الشابي
    {"first": "ومن لا يحب صعود الجبال", "second": "يعش أبد الدهر بين الحفرْ", "poet": "أبو القاسم الشابي", "theme": "effort"},
    # قائله مجهول
    {"first": "لا تحسبنّ المجد تمرًا أنت آكله", "second": "لن تبلغ المجد حتى تلعق الصبرا", "poet": "قائله مجهول", "theme": "effort"},    # أحاديث من صحيحي البخاري ومسلم فقط
    {"first": "أحبّ الأعمال إلى الله أدومها وإن قلّ", "second": "", "poet": "متفق عليه", "theme": "effort"},
    {"first": "ليس الشديد بالصُّرَعة، إنما الشديد الذي يملك نفسه عند الغضب", "second": "", "poet": "متفق عليه", "theme": "clean"},
    {"first": "نعمتان مغبونٌ فيهما كثيرٌ من الناس: الصحة والفراغ", "second": "", "poet": "رواه البخاري", "theme": "effort"},
    {"first": "المؤمن القوي خيرٌ وأحبّ إلى الله من المؤمن الضعيف، وفي كلٍّ خير، احرص على ما ينفعك، واستعن بالله ولا تعجز", "second": "", "poet": "رواه مسلم", "theme": "pride"},
]


def is_hadith(verse):
    """A hadith is not poetry: it carries its source (متفق عليه, رواه ...) where a verse has its poet."""
    return verse["poet"].startswith(("متفق", "رواه"))


def pick(theme=None, kind=None):
    """A random verse, from the given theme when there is one.
    kind: "poetry" for a بيت only, "hadith" for a hadith only, None for either."""
    pool = [v for v in VERSES if kind is None or is_hadith(v) == (kind == "hadith")]
    choices = [v for v in pool if v["theme"] == theme] or pool
    return random.choice(choices)


def as_text(verse):
    """One بيت on two lines with its poet, or a hadith with its source: ready for a notification."""
    if is_hadith(verse):
        return f"قال رسول الله ﷺ: «{verse['first']}»\n— {verse['poet']}"
    return f"{verse['first']}\n{verse['second']}\n— {verse['poet']}"
