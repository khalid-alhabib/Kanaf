"""Plain explanations for days 8 to 14, written by hand from Ibn Manzur's entries
(the same shape as scripts/gists_week1.py). Run: python3 scripts/gists_week2.py"""
import json, sqlite3
from pathlib import Path

DB = Path(__file__).parent.parent / "ios/Kanaf/Resources/lisan.sqlite"

def w(word, translit, ar, en, form_ar, form_en):
    return {"word": word, "translit": translit, "ar": ar, "en": en, "form_ar": form_ar, "form_en": form_en}

def v(by, ar, en):
    return {"by": by, "ar": ar, "en": en}

BASE_AR, BASE_EN = "الأصل: هو معنى الجذر.", "The base: the root's own meaning."

GISTS = {
    8: {  # ظنن
        "core_ar": "الظَّنّ أن تميل إلى أمرٍ لم تره بعينك: فيكون شكًّا، وقد يكون يقينًا عن تفكّر. ومنه التُّهمة، وكلّ ما لا يُوثق به.",
        "core_en": "Ẓann is leaning toward something you haven't seen yourself: a guess, or sometimes a certainty reached by thinking. From it come suspicion, and anything you can't fully trust.",
        "meanings": [
            w("الظَّنّ", "aẓ-ẓann", "الشكّ، وقد يأتي بمعنى العلم", "a guess; sometimes knowing",
              "الاسم " + BASE_AR, "The base noun: the root's own meaning."),
            w("الظِّنَّة", "aẓ-ẓinna", "التُّهمة", "suspicion",
              "على وزن فِعلة: الظنّ حين يقع على إنسان فيصير تهمة.", "Pattern fi'la: a guess aimed at a person becomes suspicion."),
            w("الظَّنِين", "aẓ-ẓanīn", "المتَّهَم", "the suspect",
              "على وزن فعيل بمعنى مفعول: مَن يُظَنّ به السوء.", "Pattern fa'īl in the sense of maf'ūl: the one suspected."),
            w("الظَّنُون", "aẓ-ẓanūn", "ما لا يُوثق به، كبئر لا يُدرى أفيها ماء", "something you can't count on",
              "على وزن فَعول: صفة لكل ما يبقى موضع شكّ.", "Pattern fa'ūl: whatever stays in doubt."),
            w("المَظِنَّة", "al-maẓinna", "الموضع الذي يُظنّ فيه الشيء ويُعرف به", "the likely place of something",
              "على وزن مَفعِلة: اسم مكان، حيث تتوقّع أن تجد الشيء.", "Pattern maf'ila: a place word, where you expect to find it."),
            w("الدَّيْن الظَّنُون", "ad-dayn aẓ-ẓanūn", "دَيْن لا يدري صاحبه أيعود إليه أم لا", "a debt you may never get back",
              "تركيب: الظنون صفة للدَّين، فعودته في شكّ.", "A phrase: the debt itself is in doubt."),
        ],
        "khilaf": [
            v("قيل", "«إيّاكم والظنّ»: أراد الشكّ تحكم به كأنه حقّ.", "\"Beware of ẓann\": a doubt you then treat as fact."),
            v("قيل", "بل أراد سوء الظنّ وتحقيقه، لا الخواطر التي لا تُدفع.", "Or: acting on bad suspicion, not passing thoughts."),
            v("رُوي عن عليّ", "«وما هو على الغيب بظنين»: أي بمتَّهَم.", "\"He is not ẓanīn about the unseen\": not suspect."),
            v("الفراء", "بل: بضعيف، والعرب تقول للضعيف: ظَنون.", "Or: not weak; the Arabs call a weak man ẓanūn."),
            v("ابن سيده", "الظنين: القليل الخير، وقيل: من تسأله وتظنّ به المنع فيكون كما ظننت.", "Ẓanīn: one of little good; or one you expect to refuse, and he does."),
        ],
    },
    9: {  # فلح
        "core_ar": "الفَلاح هو الفوز والنجاة والبقاء في الخير. وللجذر معنى آخر: الفَلْح، وهو الشقّ، ومنه الفلّاح الذي يشقّ الأرض للزرع.",
        "core_en": "Falāḥ is success that lasts: winning, being saved, staying in good. The root's other sense is falḥ, splitting, as the farmer (fallāḥ) splits the soil.",
        "meanings": [
            w("الفَلاح", "al-falāḥ", "الفوز والنجاة والبقاء في الخير", "lasting success",
              "الاسم " + BASE_AR, "The base noun: the root's own meaning."),
            w("أَفْلَحَ", "aflaḥa", "فاز وظفر", "he succeeded",
              "على وزن أفعل: صار إلى الفلاح.", "Pattern af'ala: he reached falāḥ."),
            w("المُفْلِح", "al-mufliḥ", "الفائز، كلّ من أصاب خيرًا", "one who succeeds",
              "اسم فاعل من أفلح: من نال الفلاح.", "Active participle of aflaḥa: the one who has it."),
            w("الفَلْح", "al-falḥ", "الشقّ والقطع", "splitting, cutting",
              "المعنى الثاني للجذر: شقّ الشيء.", "The root's second sense: to split."),
            w("الفَلّاح", "al-fallāḥ", "الحرّاث الذي يشقّ الأرض للزرع", "the farmer",
              "على وزن فعّال: لمن يكثر الفعل ويتّخذه حرفة.", "Pattern fa''āl: one who does it often, as a trade."),
            w("الفَلاح (السَّحور)", "al-falāḥ (suḥūr)", "السَّحور", "the meal before dawn",
              "سُمّي به لأن به بقاء الصوم.", "Named so because the fast lasts on it."),
        ],
        "khilaf": [
            v("قيل", "«حيّ على الفلاح»: هلمّوا إلى بقاء الخير.", "\"Come to falāḥ\": come to lasting good."),
            v("قيل", "وقيل: أسرعوا إلى الفوز بالبقاء الدائم.", "Or: hurry to the win of lasting life."),
            v("قيل", "وقيل: أقبلوا على النجاة.", "Or: come to safety."),
            v("قيل", "الفَلَح: شقّ في الشفة السفلى، وقيل: في وسطها، وقيل: تشقّق فيها وغلظ.", "Falaḥ: a split in the lower lip; or in its middle; or cracked, thick lips."),
            v("ابن سيده", "«وهل يُثمر أفلاحٌ بأفلاح»: قلّما يخلف الصالحين إلا صالحون.", "Good people rarely leave anything but good successors."),
            v("ابن الأعرابي", "بل معناه: كانوا كثيرين ثم ذهبوا، فأول عيشهم زيادة وآخره نقص.", "Or: they were many, then faded away."),
        ],
    },
    10: {  # روأ
        "core_ar": "رَوَّأ في الأمر: نظر فيه وتأنّى ولم يعجل بالجواب. وللحروف نفسها معنى آخر: الرّاء، شجر صغير.",
        "core_en": "Rawwa'a is to think a matter over and take your time before answering. The same letters also name rā', a small shrub.",
        "meanings": [
            w("رَوَّأَ", "rawwa'a", "نظر في الأمر وتأنّى", "he thought it over",
              "على وزن فعّل: تكرار النظر وتقليبه.", "Pattern fa''ala: looking again and again."),
            w("التَّرْوِئة", "at-tarwi'a", "التفكّر قبل الجواب", "careful thought",
              "مصدر رَوَّأ على وزن تفعِلة.", "The verbal noun of rawwa'a (taf'ila)."),
            w("الرَّوِيئة", "ar-rawī'a", "النظر والتفكّر في الأمر", "reflection",
              "اسم على وزن فعيلة، والمشهور بلا همز: الرَّوِيّة.", "A noun (fa'īla), better known without hamza: rawiyya."),
            w("الرّاء", "ar-rā'", "شجر سهليّ له ثمر أبيض", "a small shrub",
              "اسم نبات من الحروف نفسها، لا صلة له بالتفكّر.", "A plant's name from the same letters, unrelated to thinking."),
            w("أَرْوَأَت الأرض", "arwa'at al-arḍ", "كثر فيها الرّاء", "the land grew thick with rā'",
              "على وزن أفعل: صار فيها الشيء كثيرًا.", "Pattern af'ala: the place became full of it."),
        ],
        "khilaf": [
            v("قيل", "الرويئة بالهمز، وقيل: إنما هي الرويّة بلا همز، ثم همزوها على غير قياس.", "Rawī'a with hamza; or really rawiyya, with the hamza added irregularly."),
            v("قيل", "الرّاء شجر سهليّ له ثمر أبيض، وقيل: شجر أغبر له ثمر أحمر.", "Rā' has white fruit; or it is a grey shrub with red fruit."),
            v("أبو حنيفة", "الرّاءة لا تكون أطول ولا أعرض من قدر الإنسان جالسًا.", "It is no taller or wider than a person sitting down."),
            v("أبو الهيثم", "الرّاء: زبد البحر.", "Rā' is sea foam."),
        ],
    },
    11: {  # جدف
        "core_ar": "جَدَف الطائر: طار مقصوص الجناحين كأنه يردّهما إلى خلفه. ومنه مِجداف السفينة. وجدّف بالنعمة: كفرها واستقلّها.",
        "core_en": "Jadafa: a bird with clipped wings flapping as if pushing them back. From it comes the mijdāf, a boat's oar. To jaddafa a blessing is to belittle it.",
        "meanings": [
            w("جَدَفَ الطائر", "jadafa", "طار مقصوص الجناحين يردّهما إلى خلفه", "flapped with clipped wings",
              "الفعل " + BASE_AR, "The base verb: the root's own meaning."),
            w("المِجْداف", "al-mijdāf", "خشبة في رأسها لوح عريض تُدفع بها السفينة", "an oar",
              "على وزن مِفعال: اسم آلة، شُبّه بجناح الطائر.", "Pattern mif'āl: a tool word, likened to a bird's wing."),
            w("جَدَفَ المَلّاح", "jadafa al-mallāḥ", "دفع السفينة بالمجداف", "he rowed",
              "الفعل نفسه، نُقل من الطائر إلى الملّاح.", "The same verb, moved from the bird to the sailor."),
            w("التَّجْدِيف", "at-tajdīf", "كفر النعمة واستقلالها", "belittling a blessing",
              "على وزن تفعيل: مبالغة وتكرار في الفعل.", "Pattern taf'īl: doing it with force, again and again."),
            w("الأَجْدَف", "al-ajdaf", "القصير", "short",
              "على وزن أفعل: صفة.", "Pattern af'al: a describing word."),
            w("الجَدَف", "al-jadaf", "القبر", "a grave",
              "لغة في الجَدَث: العرب تعاقب بين الفاء والثاء.", "Another form of jadath: Arabs swap f and th."),
        ],
        "khilaf": [
            v("قيل", "جدف الطائر: طار مقصوص الجناحين، وقيل: كسر من جناحه شيئًا ثم مال خوفًا من الصقر.", "Clipped wings; or a broken wing, swerving in fear of the falcon."),
            v("أبو عبيد", "جذف الرجل في مشيته (أسرع) بالذال.", "For a man walking fast, it's jadhafa, with dh."),
            v("الفارسي", "بل بالدال: جدف الرجل في مشيته.", "No: it's with d."),
            v("قيل", "الجدف من الشراب: ما لم يُغطَّ.", "Jadaf as a drink: one left uncovered."),
            v("قيل", "وقيل: ما يُرمى من الشراب من زبد أو قذى، وقيل: نبات باليمن يُغني الإبل عن الماء.", "Or: the foam thrown off a drink; or a Yemeni plant that spares camels from water."),
        ],
    },
    12: {  # قرمل
        "core_ar": "القَرْمَل شجر صغير ضعيف لا يُظلّ ولا يستر. ومنه المثل: «ذليلٌ عاذ بقرملة»، لمن يستعين بمن هو أضعف منه.",
        "core_en": "Qarmal is a small, weak shrub that gives no shade or cover. The saying \"a weak man sheltering under a qarmala\" is for someone who asks help from someone weaker still.",
        "meanings": [
            w("القَرْمَل", "al-qarmal", "شجر صغار ضعاف لا شوك له", "a small weak shrub",
              "الاسم " + BASE_AR, "The base noun: the root's own meaning."),
            w("القَرْمَلة", "al-qarmala", "الشجرة الواحدة منه", "one such shrub",
              "بزيادة التاء: الواحدة من الجنس.", "With -a: one of the kind."),
            w("ذليلٌ عاذ بقَرْمَلة", "dhalīlun 'ādha bi-qarmala", "استعان بمن هو أضعف منه", "seeking help from someone weaker",
              "مثل: لأن القرملة لا تُكِنّ ولا تُظلّ.", "A proverb: the shrub gives neither shelter nor shade."),
            w("القِرْمِل", "al-qirmil", "الصغار من الإبل، وولد البُختيّ", "small camels",
              "اسم من الحروف نفسها لمعنى آخر.", "Same letters, a different meaning."),
            w("القَرامِل", "al-qarāmil", "ضفائر من شعر أو صوف تصل بها المرأة شعرها", "braids tied into hair",
              "جمع: ما يُشدّ في الشعر.", "A plural: what is tied into the hair."),
            w("قَرْمَلَ الأرنب", "qarmala", "صرعه", "knocked it down",
              "فعل رباعي على وزن فَعْلَل.", "A four-letter verb (fa'lala)."),
        ],
        "khilaf": [
            v("قيل", "القرمل نبات، وقيل: شجر صغار ضعاف لا شوك له.", "Qarmal is a plant; or small, weak, thornless trees."),
            v("ابن الأثير", "القرمل: نبات طويل الفروع ليّن.", "A soft plant with long branches."),
            v("الجوهري", "القِرمل: ولد البُختيّ.", "Qirmil: the young of a two-humped camel."),
            v("أبو الدقيش", "القرملية: أمّها البختية وأبوها الفالج.", "Its mother is two-humped, its father a big stud camel."),
        ],
    },
    13: {  # دهر
        "core_ar": "الدَّهر هو الزمان الطويل، ومدّة الحياة الدنيا كلّها. ويُقال للنازلة دهر، ودَهَره أمرٌ: أصابه مكروه.",
        "core_en": "Dahr is time in its long sweep, the whole span of life in this world. A hard blow of fate is also called dahr.",
        "meanings": [
            w("الدَّهْر", "ad-dahr", "الزمان الطويل ومدّة الدنيا", "time, the ages",
              "الاسم " + BASE_AR, "The base noun: the root's own meaning."),
            w("دُهُور", "duhūr", "جمع الدهر", "ages",
              "جمع على وزن فُعول.", "A plural (fu'ūl)."),
            w("دَهْرٌ داهِر", "dahrun dāhir", "أبد طويل، كقولهم: أبدٌ أبيد", "forever and ever",
              "على وزن فاعل من لفظ الكلمة نفسها: للمبالغة.", "Pattern fā'il from the same word: for emphasis."),
            w("الدَّهارِير", "ad-dahārīr", "تصاريف الدهر وشدائده", "the turns of time",
              "جمع على غير قياس، لا واحد له من لفظه.", "An irregular plural with no singular."),
            w("دَهَرَه أمرٌ", "dahara-hu amr", "أصابه مكروه", "misfortune struck him",
              "فعل من الاسم: الدهر بمعنى النازلة.", "A verb from the noun: dahr as a blow of fate."),
            w("ما دَهْري بكذا", "mā dahrī bi-kadhā", "ما همّي ولا عادتي", "it's not my aim or habit",
              "تعبير: الدهر بمعنى الهمّ والعادة.", "An idiom: dahr as one's aim or habit."),
        ],
        "khilaf": [
            v("قيل", "الدهر: الأمد الممدود، وقيل: ألف سنة.", "Dahr: an endless span; or a thousand years."),
            v("شمر", "الزمان والدهر واحد.", "Time (zamān) and dahr are the same."),
            v("خالد بن يزيد", "بل الزمان من شهرين إلى ستة أشهر، كزمان الحرّ والبرد، والدهر لا ينقطع.", "No: zamān is a season of months; dahr never ends."),
            v("الأزهري", "يجوز أنهما واحد في معنى دون معنى.", "They can be the same in one sense but not another."),
            v("الأزهري", "الدهارير: الدهر ذو حالين، من بؤس ونعيم.", "Dahārīr: time turning between hardship and ease."),
            v("الزمخشري", "بل هي تصاريف الدهر ونوائبه.", "Or: time's twists and blows."),
        ],
    },
    14: {  # وهث
        "core_ar": "وَهَث الشيءَ: وطئه وطئًا شديدًا. والوَهْث: أن تنهمك في الشيء وتُلقي نفسك فيه.",
        "core_en": "Wahatha is to tread on something hard. Wahth is throwing yourself wholly into something.",
        "meanings": [
            w("وَهَثَ", "wahatha", "وطئ الشيء وطئًا شديدًا", "he trod on it hard",
              "الفعل " + BASE_AR, "The base verb: the root's own meaning."),
            w("الوَهْث", "al-wahth", "الانهماك في الشيء", "being wholly absorbed",
              "المصدر على وزن فَعْل.", "The verbal noun (fa'l)."),
            w("الواهِث", "al-wāhith", "المُلقي نفسه في الشيء", "one who throws himself in",
              "اسم فاعل على وزن فاعل: من يقوم بالفعل.", "Active participle (fā'il): the one doing it."),
            w("تَوَهَّثَ في الشيء", "tawahhatha", "أمعن فيه", "he went deep into it",
              "على وزن تفعّل: الدخول في الفعل شيئًا فشيئًا.", "Pattern tafa''ala: going in step by step."),
        ],
        "khilaf": [
            v("قيل", "الواهث: المُلقي نفسه في الشيء.", "Wāhith: one who throws himself into a thing."),
            v("ابن سيده في المحكم", "بل المُلقي نفسه في هلكة.", "Or: into ruin."),
        ],
    },
}

if __name__ == "__main__":
    db = sqlite3.connect(DB)
    for day, gist in GISTS.items():
        db.execute("UPDATE roots SET gist = ? WHERE day = ?", (json.dumps(gist, ensure_ascii=False), day))
    db.commit()
    print("saved", sorted(GISTS))
