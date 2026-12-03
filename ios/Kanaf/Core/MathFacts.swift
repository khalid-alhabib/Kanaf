import Foundation

/// One fact each time you open the Numbers tab: calculus (Calc 1–3) or a data tip about your own logs.
/// The developer breathes math. Every line here must stay true.
struct Fact { let tag: String; let en: String; let ar: String }

enum MathFacts {
    static let all: [Fact] = [
        // Calculus
        Fact(tag: "Calc 1", en: "d/dx eˣ = eˣ. The only function (up to a constant factor) that is its own derivative.",
             ar: "مشتقة eˣ هي eˣ نفسها، وهي الدالة الوحيدة (مع ضربها في ثابت) التي تساوي مشتقتها."),
        Fact(tag: "Calc 1", en: "lim (x→0) sin x / x = 1, which is why sin′(x) = cos x.",
             ar: "نهاية sin x / x عندما x→0 تساوي 1، ومنها كانت مشتقة sin x هي cos x."),
        Fact(tag: "Calc 1", en: "The Fundamental Theorem: d/dx ∫ₐˣ f(t) dt = f(x). Integrals and derivatives undo each other.",
             ar: "المبرهنة الأساسية: مشتقة ∫ₐˣ f(t) dt هي f(x)، فالتكامل والاشتقاق عمليتان متعاكستان."),
        Fact(tag: "Calc 1", en: "∫ 1/x dx = ln|x| + C. The one power rule can't handle (n = −1).",
             ar: "∫ 1/x dx = ln|x| + C، وهي الحالة الوحيدة التي لا تنطبق عليها قاعدة القوى (n = −1)."),
        Fact(tag: "Calc 1", en: "Your “Who’s ahead” line is a running total: a sum, the discrete cousin of an integral. Its slope is your logs per day: a derivative.",
             ar: "خط «من المتقدّم» مجموع تراكمي، وهو الصورة المتقطعة للتكامل، وميله هو عدد تسجيلاتك في اليوم: مشتقة."),
        Fact(tag: "Calc 2", en: "1 + 1/2 + 1/3 + 1/4 + … diverges, even though the terms go to 0.",
             ar: "المتسلسلة 1 + 1/2 + 1/3 + … متباعدة، مع أن حدودها تقترب من الصفر."),
        Fact(tag: "Calc 2", en: "1 + 1/4 + 1/9 + 1/16 + … = π²/6. Euler solved this, the Basel problem, in 1734.",
             ar: "1 + 1/4 + 1/9 + 1/16 + … = π²/6، وهي «مسألة بازل» التي حلّها أويلر سنة 1734."),
        Fact(tag: "Calc 2", en: "eˣ = 1 + x + x²/2! + x³/3! + … for every real x.",
             ar: "eˣ = 1 + x + x²/2! + x³/3! + … لكل عدد حقيقي x."),
        Fact(tag: "Calc 2", en: "Arc length of y = f(x) from a to b: L = ∫ₐᵇ √(1 + f′(x)²) dx.",
             ar: "طول منحنى y = f(x) من a إلى b هو L = ∫ₐᵇ √(1 + f′(x)²) dx."),
        Fact(tag: "Calc 3", en: "The gradient ∇f points in the direction of steepest ascent, and its length is that steepest rate.",
             ar: "المتجه ∇f يشير إلى اتجاه أسرع صعود، وطوله هو معدل ذلك الصعود."),
        Fact(tag: "Calc 3", en: "∬ over the unit disk of 1 dA = π. In polar form: ∫ from 0 to 2π ∫ from 0 to 1 of r dr dθ.",
             ar: "تكامل 1 على قرص الوحدة يساوي π، وبالإحداثيات القطبية: تكامل r dr dθ مع r من 0 إلى 1 و θ من 0 إلى 2π."),
        Fact(tag: "Calc 3", en: "Divergence theorem: the flux out of a closed surface equals ∭ div F dV inside it.",
             ar: "مبرهنة التباعد: التدفق الخارج من سطح مغلق يساوي ∭ div F dV داخله."),
        Fact(tag: "Calc 3", en: "Clairaut: if f has continuous second partials, f_xy = f_yx. Order doesn't matter.",
             ar: "مبرهنة كليرو: إذا كانت المشتقات الجزئية الثانية متصلة فإن f_xy = f_yx، فالترتيب لا يهم."),
        // Data tips about your own logs
        Fact(tag: "Data", en: "For a typical day, use the median, not the mean. One huge day pulls the mean up; the median doesn't move.",
             ar: "لليوم المعتاد استخدم الوسيط لا المتوسط، فيوم واحد كبير يرفع المتوسط ولا يحرّك الوسيط."),
        Fact(tag: "Data", en: "Compare rates, not totals, when periods differ: logs per active day is fairer than total logs.",
             ar: "إذا اختلفت المدد فقارن المعدلات لا المجاميع: التسجيلات لكل يوم نشط أعدل من مجموعها."),
        Fact(tag: "Data", en: "A 7-day moving average smooths out weekends and shows your real trend.",
             ar: "المتوسط المتحرك لسبعة أيام يزيل أثر عطلة الأسبوع ويُظهر اتجاهك الحقيقي."),
        Fact(tag: "Data", en: "Consistency is a small standard deviation: logging 1 a day beats 7 on Sunday and 0 after, with the same mean.",
             ar: "الثبات انحراف معياري صغير: تسجيلة كل يوم أفضل من سبع يوم الأحد وصفر بعده، والمتوسط واحد."),
        Fact(tag: "Data", en: "Correlation isn’t causation. If Gym days are also Reading days, one doesn’t have to cause the other.",
             ar: "الارتباط ليس سببية: إن اجتمعت أيام النادي وأيام القراءة فلا يلزم أن إحداهما سبب الأخرى."),
        Fact(tag: "Data", en: "Plot before you summarise. A chart shows patterns an average hides.",
             ar: "ارسم قبل أن تلخّص، فالرسم يُظهر أنماطًا يخفيها المتوسط."),
        Fact(tag: "Data", en: "Two weeks is a small sample. Wait for a few fortnights before calling something a trend.",
             ar: "أسبوعان عيّنة صغيرة، فانتظر عدة أسابيع قبل أن تحكم بوجود اتجاه."),
        Fact(tag: "Data", en: "Removed categories keep their logs, so your history stays complete. Deleting data biases the past.",
             ar: "الفئات المحذوفة تبقى سجلاتها، فيبقى تاريخك كاملًا، وحذف البيانات يحرّف الماضي."),
    ]

    static func random() -> Fact { all.randomElement()! }
}
