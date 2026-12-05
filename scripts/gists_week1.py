"""Plain explanations for the first days, written by hand from Ibn Manzur's entries
(the same shape scripts/explain_lisan.py writes). Run: python3 scripts/gists_week1.py"""
import json, sqlite3
from pathlib import Path

DB = Path(__file__).parent.parent / "ios/Kanaf/Resources/lisan.sqlite"

def w(word, translit, ar, en, form_ar, form_en):
    return {"word": word, "translit": translit, "ar": ar, "en": en, "form_ar": form_ar, "form_en": form_en}

def v(by, ar, en):
    return {"by": by, "ar": ar, "en": en}

GISTS = {
    0: {  # كنف
        "core_ar": "الكَنَف هو الجانب. ومن كان في كَنَف أحد فهو إلى جانبه، في ظلّه وحمايته.",
        "core_en": "Kanaf means a side. To be in someone's kanaf is to be at their side, in their shelter and care.",
        "meanings": [
            w("الكَنَف", "al-kanaf", "الجانب", "side",
              "الاسم الأصل: هو معنى الجذر.", "The base noun: the root's own meaning."),
            w("أَكْناف", "aknāf", "النواحي، مثل أكناف الوادي", "sides, all around",
              "جمع كَنَف على وزن أفعال.", "The plural of kanaf (pattern af'āl)."),
            w("كَنَفَهُ", "kanafahu", "حفظه وأعانه وضمّه إليه", "he took care of him",
              "الفعل: أن تجعل أحدًا في جانبك.", "The verb: to bring someone to your side."),
            w("اكْتَنَفَهُ", "iktanafahu", "أحاط به من كل جانب", "surrounded him",
              "على وزن افتعل (ومثله تكنّفه): صار الجانب جوانب، فهي إحاطة.", "Pattern ifta'ala: one side becomes every side."),
            w("المُكانَفة", "al-mukānafa", "المعاونة", "helping each other",
              "على وزن مفاعلة: فعلٌ بين اثنين، كلٌّ في جانب صاحبه.", "Pattern mufā'ala: done between two, each at the other's side."),
            w("الكَنِيف", "al-kanīf", "كل ما يستر، كحظيرة تقي الإبل البرد", "a shelter, a pen",
              "على وزن فعيل بمعنى فاعل: الشيء الذي يستر ويحمي.", "Pattern fa'īl: the thing that shelters."),
        ],
        "khilaf": [
            v("ابن المبارك", "«يضع عليه كنفه» في الحديث: يستره.", "\"He places His kanaf over him\": He covers him."),
            v("قيل", "بل: يرحمه ويلطف به.", "Or: He shows him mercy and kindness."),
            v("ابن شميل", "أي رحمته وبرّه، تمثيلًا بظلّ الرحمة.", "His mercy and goodness, like being under its shade."),
            v("ابن سيده", "الناقة الكَنُوف: التي تبرك في ناحية الإبل تتّقي الريح والبرد.", "A kanūf she-camel kneels among the herd, out of the wind."),
            v("قيل", "بل التي تبرك ناحيةً وحدها تستقبل الريح لقوّتها.", "Or: one that kneels apart, facing the wind, being strong."),
        ],
    },
    1: {  # حوص
        "core_ar": "الحَوْص هو الخياطة. ومنه سُمّي ضيق العين حَوَصًا، كأنها خِيطت.",
        "core_en": "Hawṣ means sewing. From it, narrow eyes are called ḥawaṣ, as if sewn half shut.",
        "meanings": [
            w("حاصَ الثوبَ", "ḥāṣa", "خاطه", "he sewed it",
              "الفعل الأصل: هو معنى الجذر.", "The base verb: the root's own meaning."),
            w("الحَوَص", "al-ḥawaṣ", "ضيق في العين", "narrowness of the eye",
              "على وزن فَعَل: صفة في الخِلقة، كأن العين خِيطت.", "Pattern fa'al: a trait of the body, as if the eye were sewn."),
            w("أَحْوَص", "aḥwaṣ", "ضيّق العينين (والمؤنث حَوْصاء)", "narrow-eyed",
              "على وزن أفعل وفعلاء: وزن الصفات الظاهرة في الخِلقة.", "Pattern af'al: the pattern for visible bodily traits."),
            w("يُحاوِص", "yuḥāwiṣ", "ينظر إلى أحد بطرف عينه ويُخفي ذلك", "glances at someone sideways",
              "على وزن يُفاعل: فعلٌ نحو شخص آخر.", "Pattern yufā'il: something done toward another person."),
            w("بئر حَوْصاء", "bi'r ḥawṣā'", "بئر ضيّقة", "a narrow well",
              "اتّسع معنى الضيق من العين إلى غيرها.", "The narrowness spreads from eyes to other things."),
            w("طعن في حَوْصه", "ṭa'ana fī ḥawṣih", "أفسد ما أصلحه غيره", "undid someone's work",
              "مَثَل: أن تخرق ما خاطه غيرك.", "An idiom: tearing what someone else sewed."),
        ],
        "khilaf": [
            v("قيل", "الحَوْص: الخياطة بغير رقعة، في جلد أو خفّ بعير خاصة.", "Hawṣ is sewing without a patch, only in leather or a camel's foot."),
            v("ابن بري", "الحَوْص: الخياطة المتباعدة.", "Hawṣ is wide, loose stitching."),
            v("الجوهري", "الحَوْص: الخياطة والتضييق بين الشيئين.", "Hawṣ is sewing, and drawing two things close."),
            v("قيل", "الحَوَص: ضيق في مؤخّر العين، وقيل: في شقّها، وقيل: في إحدى العينين دون الأخرى.", "Ḥawaṣ: narrow at the eye's corner; or its opening; or in one eye only."),
            v("الأزهري", "الحَوَص عند جميعهم ضيق في العينين معًا.", "All agree it is narrowness in both eyes together."),
        ],
    },
    2: {  # لغن
        "core_ar": "اللُّغْن لحمٌ في الحلق تحت الأذن. ويُقال لمن تُنكر كلامه: جئتَ بلُغن غيرك.",
        "core_en": "Lughn is a piece of flesh in the throat below the ear. 'You speak with another's lughn' means your words are not to be trusted.",
        "meanings": [
            w("اللُّغْن", "al-lughn", "وتر أو لحمة عند باطن الأذن في الحلق", "a cord of flesh in the throat",
              "الاسم الأصل: هو معنى الجذر.", "The base noun: the root's own meaning."),
            w("اللُّغْنُون", "al-lughnūn", "اللحم تحت الفكّين (والجمع لغانين)", "the flesh under the jaw",
              "على وزن فُعلول: لغة في اللُّغدود، بالمعنى نفسه.", "Pattern fu'lūl: another form of lughdūd, same meaning."),
            w("جئتَ بلُغن غيرك", "lughn ghayrik", "تكلّمتَ بكلام منكَر", "you speak words not worth taking",
              "استعارة: من الحلق إلى الكلام الذي يخرج منه.", "A figure of speech: from the throat to the words that leave it."),
            w("الْغانَّ النبتُ", "ilghānna", "طال والتفّ فهو مُلغانّ", "grew tall and thick",
              "على وزن افعالّ: يدلّ على قوة الصفة وكثرتها.", "Pattern if'ālla: the quality at its strongest."),
            w("لَغَنَّ", "laghanna", "بمعنى لَعَلَّ عند بعض بني تميم", "perhaps (a Tamim dialect)",
              "حرف: لهجة في لَعَلّ.", "A particle: a dialect form of la'alla."),
        ],
        "khilaf": [
            v("قيل", "اللُّغن: الوتر عند باطن الأذن يتمدّد إذا تقيّأ الإنسان.", "Lughn is the cord inside the ear that stretches when one is sick."),
            v("قيل", "بل ناحية من اللهاة مشرفة على الحلق.", "Or: part of the uvula overlooking the throat."),
            v("ابن الأعرابي", "اللُّغنون أيضًا: الخيشوم.", "Lughnūn also means the inside of the nose."),
        ],
    },
}

if __name__ == "__main__":
    db = sqlite3.connect(DB)
    for day, gist in GISTS.items():
        db.execute("UPDATE roots SET gist = ? WHERE day = ?", (json.dumps(gist, ensure_ascii=False), day))
    db.commit()
    print("saved", sorted(GISTS))
