"""
Plain explanations of every root in lisan.sqlite, in our own words, from Ibn Manzur's entry.

For each root Claude reads the whole entry and writes:
  core_ar / core_en - what the root means at heart, in one or two simple sentences
  meanings          - up to 6 of its words: the word, how to say it in Latin letters, a simple meaning
                      in Arabic and in English, and a short note on what this form adds to the meaning
  khilaf            - where the scholars in the entry disagree on a meaning: each view, and who held it
They're saved as JSON in a new column, roots.gist. The app shows them above Ibn Manzur's own text.

Steps (each costs money, so run them in order and look at the sample first):
  python3 scripts/explain_lisan.py sample 10      # 10 roots now, printed, to judge the quality and cost
  python3 scripts/explain_lisan.py submit         # every root without a gist, as one batch (half price)
  python3 scripts/explain_lisan.py collect        # when the batch has ended: save the results
  python3 scripts/explain_lisan.py redo 0 5 9     # write these days again (after changing the rules)
Needs Claude API access: `ant auth login` (or ANTHROPIC_API_KEY).
"""
import json, sqlite3, sys, time
from pathlib import Path

import anthropic
from anthropic.types.message_create_params import MessageCreateParamsNonStreaming
from anthropic.types.messages.batch_create_params import Request

DB = Path(__file__).parent.parent / "ios/Kanaf/Resources/lisan.sqlite"
BATCH_FILE = Path(__file__).parent / ".explain_batch_id"
MODEL = "claude-opus-5-5"

SYSTEM = """You explain entries of Lisan al-Arab (لسان العرب) by Ibn Manzur for a habit app that teaches one Arabic root a day.
Many readers don't know Arabic. Read the whole entry, then explain it in your own words; never copy long passages.

Rules:
- Say only what the entry supports. If the entry is short or unclear, say less rather than guess.
- core_ar: one or two short sentences in simple Modern Standard Arabic: what the root means at heart.
- core_en: the same in plain English, for someone who has never studied Arabic.
- Be obvious. A reader should understand each meaning at a glance: short, everyday words, no rare synonyms,
  never explain a word with another hard word.
- meanings: up to 6 words from the entry built on this root, the most useful first. For each:
  word (Arabic, fully vowelled), translit (simple Latin letters, e.g. "kanaf"), ar (a simple meaning in Arabic),
  en (a simple meaning in English, a few words),
  form_ar / form_en: one short line on how this form changes the meaning from the core, naming the pattern
  where it helps (e.g. «على وزن تفعّل: صار الفعل من كل جانب» / "takes the pattern tafa''ala: done from every side").
  For the plain base word, say it's the root meaning.
- khilaf: only where the entry itself records a disagreement about a meaning (قيل، وقال فلان، وقال غيره، اختلفوا).
  One item per view: ar and en (the view, simply), by (the scholar named in the entry, e.g. "الأصمعي", or "قيل"
  when unnamed). Never invent a disagreement or a name; if the entry has none, give an empty list.
- Leave out anything sexual, crude, or about private body parts, and curse words. Ordinary body parts are fine.
- Western digits only (1 2 3). No dots between words in labels."""

SCHEMA = {
    "type": "object",
    "properties": {
        "core_ar": {"type": "string"},
        "core_en": {"type": "string"},
        "meanings": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {
                    "word": {"type": "string"},
                    "translit": {"type": "string"},
                    "ar": {"type": "string"},
                    "en": {"type": "string"},
                    "form_ar": {"type": "string"},
                    "form_en": {"type": "string"},
                },
                "required": ["word", "translit", "ar", "en", "form_ar", "form_en"],
                "additionalProperties": False,
            },
        },
        "khilaf": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {
                    "ar": {"type": "string"},
                    "en": {"type": "string"},
                    "by": {"type": "string"},
                },
                "required": ["ar", "en", "by"],
                "additionalProperties": False,
            },
        },
    },
    "required": ["core_ar", "core_en", "meanings", "khilaf"],
    "additionalProperties": False,
}


def params(root, text):
    return MessageCreateParamsNonStreaming(
        model=MODEL,
        max_tokens=16000,
        system=[{"type": "text", "text": SYSTEM, "cache_control": {"type": "ephemeral"}}],
        messages=[{"role": "user", "content": f"الجذر: {root}\n\nالمادة في لسان العرب:\n{text}"}],
        output_config={"effort": "medium", "format": {"type": "json_schema", "schema": SCHEMA}},
    )


def connect():
    db = sqlite3.connect(DB)
    cols = [r[1] for r in db.execute("PRAGMA table_info(roots)")]
    if "gist" not in cols:
        db.execute("ALTER TABLE roots ADD COLUMN gist TEXT")
    return db


def text_of(message):
    if message.stop_reason == "refusal":
        return None
    return next((b.text for b in message.content if b.type == "text"), None)


def sample(n, days=None):
    client, db = anthropic.Anthropic(), connect()
    if days:
        rows = db.execute(f"SELECT day, root, text FROM roots WHERE day IN ({','.join('?' * len(days))})", days).fetchall()
    else:
        rows = db.execute("SELECT day, root, text FROM roots WHERE gist IS NULL ORDER BY day LIMIT ?", (n,)).fetchall()
    tokens_in = tokens_out = 0
    for day, root, text in rows:
        msg = client.messages.create(**params(root, text))
        tokens_in += msg.usage.input_tokens + (msg.usage.cache_read_input_tokens or 0) + (msg.usage.cache_creation_input_tokens or 0)
        tokens_out += msg.usage.output_tokens
        body = text_of(msg)
        print(f"\n=== {day} {root}\n{body}")
        if body:
            db.execute("UPDATE roots SET gist = ? WHERE day = ?", (body, day))
    db.commit()
    total = db.execute("SELECT COUNT(*) FROM roots").fetchone()[0]
    # Batch is half price: $2 per million input, $10 per million output for this model.
    per_root = (tokens_in * 2 + tokens_out * 10) / 1e6 / max(len(rows), 1)
    print(f"\n{len(rows)} roots: {tokens_in} tokens in, {tokens_out} out. "
          f"Estimated batch cost for all {total}: about ${per_root * total:.0f}")


def submit():
    client, db = anthropic.Anthropic(), connect()
    rows = db.execute("SELECT day, root, text FROM roots WHERE gist IS NULL").fetchall()
    batch = client.messages.batches.create(
        requests=[Request(custom_id=f"day-{day}", params=params(root, text)) for day, root, text in rows])
    BATCH_FILE.write_text(batch.id)
    print(f"submitted {len(rows)} roots as batch {batch.id}")


def collect():
    client, db = anthropic.Anthropic(), connect()
    batch_id = BATCH_FILE.read_text().strip()
    while (batch := client.messages.batches.retrieve(batch_id)).processing_status != "ended":
        print(f"still processing: {batch.request_counts.processing} left")
        time.sleep(60)
    saved = failed = 0
    for result in client.messages.batches.results(batch_id):
        day = int(result.custom_id.split("-")[1])
        body = text_of(result.result.message) if result.result.type == "succeeded" else None
        if body:
            json.loads(body)  # must be valid JSON
            db.execute("UPDATE roots SET gist = ? WHERE day = ?", (body, day))
            saved += 1
        else:
            failed += 1
    db.commit()
    print(f"saved {saved}; {failed} failed (run submit again to retry just those)")


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "sample":
        sample(int(sys.argv[2]) if len(sys.argv) > 2 else 10)
    elif command == "redo":
        sample(0, [int(d) for d in sys.argv[2:]])
    elif command == "submit":
        submit()
    elif command == "collect":
        collect()
    else:
        print(__doc__)
