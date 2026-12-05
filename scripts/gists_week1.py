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
    3: {  # شرق
        "core_ar": "شَرَقَت الشمس: طلعت. ومن الجذر نفسه معنى ثانٍ: الشَّرَق، وهو الغَصّة بالماء أو الريق.",
        "core_en": "Sharaqa means the sun rose. The same letters also give a second meaning: sharaq, choking on water or saliva.",
        "meanings": [
            w("شَرَقَت الشمس", "sharaqat", "طلعت", "the sun rose",
              "الفعل الأصل: هو معنى الجذر.", "The base verb: the root's own meaning."),
            w("أَشْرَقَت", "ashraqat", "أضاءت وانبسط نورها على الأرض", "shone, lit everything up",
              "على وزن أفعل: من الطلوع إلى الإضاءة.", "Pattern af'ala: from rising to shining."),
            w("المَشْرِق", "al-mashriq", "موضع طلوع الشمس", "the east, where the sun rises",
              "اسم مكان، وقياسه المَشْرَق بالفتح لكنه جاء بالكسر.", "A noun of place (the expected form was mashraq)."),
            w("شَرَّقوا", "sharraqū", "ساروا نحو المشرق", "they headed east",
              "على وزن فعّل: الاتجاه نحو الجهة.", "Pattern fa''ala: heading toward a direction."),
            w("أيام التشريق", "ayyām at-tashrīq", "الأيام الثلاثة بعد يوم النحر", "the three days after Eid al-Adha",
              "التشريق مصدر فعّل: تقطيع اللحم وبسطه في الشمس ليجفّ.", "Tashrīq: laying meat out in the sun to dry."),
            w("الشَّرَق", "ash-sharaq", "الغَصّة بالماء أو الريق", "choking on water",
              "معنى ثانٍ للجذر: شَرِقَ بالكسر غير شَرَقَ بالفتح.", "A second sense: shariqa (with i) differs from sharaqa."),
        ],
        "khilaf": [
            v("قيل", "شَرَقت: طلعت، وأشرقت: أضاءت.", "Sharaqat: it rose; ashraqat: it shone."),
            v("سيبويه", "بل شَرَقت وأشرقت معًا بمعنى أضاءت.", "Both mean it shone."),
            v("أبو عبيد", "أيام التشريق: لأنهم كانوا يشرّقون فيها لحوم الأضاحي.", "Named because they dried sacrificial meat in the sun."),
            v("ابن الأعرابي", "بل لأن الهدي لا يُنحر حتى تشرق الشمس.", "Because the offering isn't slaughtered until sunrise."),
            v("أبو عبيد", "وقيل: لأنها تتبع يوم النحر، وصلاته بعد الشروق (وهو أعجب القولين إليه).", "Or: they follow Eid day, whose prayer is after sunrise (his preferred view)."),
            v("الفرّاء", "«لا شرقية ولا غربية»: تصيبها الشمس غدوة وعشيًّا، وهو قول أكثر المفسّرين.", "\"Neither eastern nor western\": sun reaches it morning and evening."),
            v("الحسن", "بل ليست من شجر الدنيا، فهي من شجر الجنة. (والأزهري يرى القول الأول أولى.)", "It's not of this world's trees but of Paradise (al-Azhari prefers the first)."),
        ],
    },
    4: {  # خذف
        "core_ar": "الخَذْف هو رمي حصاة صغيرة بين إصبعين. ومنه قيل للسريع من الدواب: خَذُوف، كأنه يرمي الحصى من سرعته.",
        "core_en": "Khadhf is flicking a small pebble from between two fingers. A fast animal is called khadhūf, as if it flicks up stones as it runs.",
        "meanings": [
            w("الخَذْف", "al-khadhf", "رمي الحصاة الصغيرة بالأصابع", "flicking a pebble",
              "المصدر: هو معنى الجذر.", "The verbal noun: the root's own meaning."),
            w("خَذَفَ", "khadhafa", "رمى بالحصى", "he flicked stones",
              "الفعل الماضي من الجذر.", "The past-tense verb."),
            w("حَصى الخَذْف", "ḥaṣā al-khadhf", "حصى صغار بقدر ما يُرمى بالأصابع", "pebbles small enough to flick",
              "إضافة تحدد الحجم: مثل حصى رمي الجمار في الحج.", "Names the size: like the pebbles thrown at the Jamarat in Hajj."),
            w("المِخْذَفة", "al-mikhdhafa", "المِقلاع، أداة يُرمى بها الحجر", "a sling",
              "على وزن مِفعلة: الأداة التي يُفعل بها الفعل.", "Pattern mif'ala: the tool used for the action."),
            w("الخَذُوف", "al-khadhūf", "الدابة السريعة، أو السمينة", "a swift (or plump) animal",
              "على وزن فَعول: صيغة مبالغة، كثيرة الفعل.", "Pattern fa'ūl: one who does it a lot."),
            w("الخَذَفان", "al-khadhafān", "ضرب من سير الإبل السريع", "a fast camel pace",
              "على وزن فَعَلان: يدل على حركة واضطراب.", "Pattern fa'alān: a word of motion."),
        ],
        "khilaf": [
            v("الأزهري", "الخَذْف: الرمي بالحصى الصغار بأطراف الأصابع.", "Khadhf is throwing small pebbles with the fingertips."),
            v("قيل", "خُصّ به رمي الحصى دون غيره.", "Some limit it to pebbles alone."),
            v("الجوهري", "الخَذُوف: الأتان تخذف الحصى من سرعتها.", "Khadhūf: a she-donkey that kicks up stones from speed."),
            v("الأصمعي", "بل الخَذُوف: التي تدنو من الأرض من السِّمَن.", "Or: one so plump she sits low to the ground."),
            v("قيل", "وقيل: التي ترفع رجليها إلى شقّ بطنها.", "Or: one that lifts her legs up toward her belly."),
        ],
    },
    5: {  # شطن
        "core_ar": "الشَّطَن هو الحبل الطويل. ومنه شَطَنَ: بَعُد، كأن الحبل يمتدّ بعيدًا. ومن البُعد جاءت كلمة الشيطان: البعيد عن الخير.",
        "core_en": "Shaṭan is a long rope. From it, shaṭana means to be far, like a rope stretching away. From that farness comes shayṭān: the one far from good.",
        "meanings": [
            w("الشَّطَن", "ash-shaṭan", "الحبل الطويل الشديد الفتل", "a long, tightly twisted rope",
              "الاسم الأصل: هو معنى الجذر، وجمعه أشطان.", "The base noun; plural ashṭān."),
            w("شَطَنَ", "shaṭana", "بَعُد", "was far away",
              "الفعل: من امتداد الحبل إلى البُعد.", "The verb: from a stretching rope to being far."),
            w("الشاطِن", "ash-shāṭin", "البعيد عن الحق، والخبيث", "far from the truth; wicked",
              "اسم الفاعل: من اتصف بالبُعد.", "The active participle: one who is far."),
            w("شَطُون", "shaṭūn", "بعيد، أو عسير ملتوٍ (بئر شطون، حرب شطون)", "distant; hard and twisting",
              "على وزن فَعول: صفة قوية ثابتة.", "Pattern fa'ūl: a strong, lasting trait."),
            w("الشَّيْطان", "ash-shayṭān", "كل عاتٍ متمرّد من الجن والإنس والدوابّ", "any defiant rebel; Satan",
              "على وزن فَيْعال: من بَعُد عن الخير بُعدًا شديدًا.", "Pattern fay'āl: one gone far from good."),
            w("تَشَيْطَنَ", "tashayṭana", "فعل فعل الشياطين", "acted like a devil",
              "على وزن تفيعل: صار مثله.", "Pattern tafay'ala: became like one."),
        ],
        "khilaf": [
            v("قيل", "الشطن: الحبل، وقيل: الحبل الطويل خاصة.", "Any rope; or only a long one."),
            v("الأزهري", "الشيطان من شَطَنَ: بَعُد، والنون أصلية (والدليل جمعه: شياطين). وهو القول الأكثر.", "From shaṭana (to be far); the n is part of the root. The majority view."),
            v("قيل", "بل من شاط يشيط: هلك واحترق، والنون زائدة.", "Or from shāṭa (to burn and perish), with an added n."),
            v("ابن الأثير", "إن كانت النون أصلية فمن البُعد أو من الحبل الطويل كأنه طال في الشر، وإلا فمن شاط أو استشاط غضبًا. والأول أصح.", "Root n: far, or a long rope (long in evil); else from burning anger. The first is sounder."),
            v("الزجاج", "«طلعها كأنه رؤوس الشياطين»: تشبيه بأقبح ما يُتخيّل.", "Likened to the ugliest thing one can imagine."),
            v("قيل", "بل الشياطين هنا حيّات لها أعراف، وقيل: نبت قبيح معروف.", "Or: crested snakes; or a known ugly plant."),
        ],
    },
    6: {  # غطرس
        "core_ar": "الغَطْرسة هي التكبّر والتعالي على الناس، والإعجاب بالنفس.",
        "core_en": "Ghaṭrasa is arrogance: looking down on others and being full of yourself.",
        "meanings": [
            w("الغَطْرسة", "al-ghaṭrasa", "الكِبر والتعالي على الأقران", "arrogance",
              "المصدر: هو معنى الجذر.", "The verbal noun: the root's own meaning."),
            w("تَغَطْرَسَ", "taghaṭrasa", "تكبّر وتعالى", "he acted arrogantly",
              "على وزن تفعلل: صار الشيء صفة يتلبّس بها صاحبها.", "Pattern tafa'lala: taking on a quality as one's own."),
            w("المُتَغَطْرِس", "al-mutaghaṭris", "المتكبّر الظالم", "an arrogant bully",
              "اسم الفاعل: من يفعل ذلك.", "The active participle: the one who does it."),
            w("الغِطْرِيس", "al-ghiṭrīs", "الظالم المتكبّر", "a tyrant",
              "صفة ثابتة فيه، لا مرّة واحدة.", "A lasting trait, not a single act."),
            w("تغطرس في مِشيته", "taghaṭrasa fī mishyatih", "تبختر في مشيه", "strutted",
              "المعنى نفسه في الحركة: الكِبر في المشي.", "The same pride, shown in how one walks."),
        ],
        "khilaf": [
            v("قيل", "الغطرسة: الإعجاب بالشيء والتطاول على الأقران.", "Being full of oneself and lording over one's peers."),
            v("قيل", "بل هي الظلم والتكبّر.", "Or: injustice and pride."),
            v("المؤرّج", "تغطرس: تبختر في مشيته، أو تعسّف الطريق.", "To strut, or to take a road recklessly."),
            v("هذيل", "المتغطرس في كلامهم: البخيل.", "In the speech of Hudhayl, it means a miser."),
        ],
    },
    7: {  # جعل
        "core_ar": "جَعَلَ: صيّر الشيء على حال، أو وضعه، أو صنعه. ومنه الجُعْل: الأجر الذي تجعله لمن يعمل لك.",
        "core_en": "Ja'ala means to make something into something, to place it, or to make it. From it, ju'l is the fee you set for someone's work.",
        "meanings": [
            w("جَعَلَ", "ja'ala", "صيّر، ووضع، وصنع", "made, placed, turned into",
              "الفعل الأصل: هو معنى الجذر، ويتلوّن معناه بما بعده.", "The base verb: its sense shifts with what follows it."),
            w("جَعَلَ يفعل", "ja'ala yaf'al", "بدأ يفعل وأخذ فيه", "began to do",
              "إذا تبعه فعل صار بمعنى «بدأ»، مثل طَفِق.", "Followed by a verb, it means \"began\", like ṭafiqa."),
            w("الجُعْل", "al-ju'l", "الأجر على عمل", "a fee, a reward for work",
              "اسم على وزن فُعل: ما يُجعل للعامل.", "A noun (fu'l): what is set aside for the worker."),
            w("الجَعالة", "al-ja'āla", "ما يُجعل للإنسان على عمل؛ وقيل: الرشوة", "a payment for a task",
              "على وزن فَعالة: اسم لما يُعطى.", "Pattern fa'āla: the thing given."),
            w("تَجاعَلوا", "taja'alū", "جعلوا الشيء بينهم", "agreed it among themselves",
              "على وزن تفاعل: فعلٌ يشترك فيه أكثر من واحد.", "Pattern tafā'ala: done together by several people."),
            w("الجُعَل", "al-ju'al", "خنفساء سوداء (أبو جعران)", "the dung beetle",
              "اسم حيوان من الجذر نفسه، لا علاقة له بالمعنى الأول.", "An animal's name from the same letters, unrelated to the first sense."),
        ],
        "khilaf": [
            v("الزجاج", "«جعلناه قرآنًا عربيًّا»: بيّنّاه.", "\"We made it an Arabic Qur'an\": We made it clear."),
            v("قيل", "بل: قلناه، وقيل: صيّرناه.", "Or: We said it; or: We made it so."),
            v("الزجاج", "«وجعلوا الملائكة… إناثًا»: الجَعل هنا القول والحكم على الشيء.", "Here ja'l means to call and judge something so."),
            v("سيبويه", "جعلتُ متاعك بعضه فوق بعض: ألقيته، وقال مرّة: عملته.", "Sībawayh: \"placed\", and once \"made\"."),
            v("قيل", "الجَعْلة: الفسيلة، وقيل: النخلة القصيرة، وقيل: التي فاتت اليد.", "Ja'la: a young palm; or a short palm; or one beyond reach."),
        ],
    },
}

if __name__ == "__main__":
    db = sqlite3.connect(DB)
    for day, gist in GISTS.items():
        db.execute("UPDATE roots SET gist = ? WHERE day = ?", (json.dumps(gist, ensure_ascii=False), day))
    db.commit()
    print("saved", sorted(GISTS))
