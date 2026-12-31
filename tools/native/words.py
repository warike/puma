# The words of a text as the bench compares them, the share of them that is wrong, and which came out different.
# Used by bench.py and call.py.
import difflib, re

# The models write numbers as digits: a number said as a word counts as its digits.
NUMBERS = {word: str(value) for names in [
    "zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty",
    "nul een twee drie vier vijf zes zeven acht negen tien elf twaalf dertien veertien vijftien zestien zeventien achttien negentien twintig",
    "cero uno dos tres cuatro cinco seis siete ocho nueve diez once doce trece catorce quince dieciséis diecisiete dieciocho diecinueve veinte",
] for value, word in enumerate(names.split())} | {"thirty": "30", "forty": "40", "fifty": "50", "dertig": "30", "veertig": "40",
                                                   "treinta": "30", "cuarenta": "40", "cincuenta": "50"}
# Both sides are read the same way, so "once" in English as 11 does no harm. "een" and "uno" are also "a".
for word in ["een", "uno"]: NUMBERS.pop(word)


def words(text):
    # Speakers' names before a colon at the start of a line are not what was said.
    text = re.sub(r"(?m)^[^:\n]{1,40}:\s", " ", text)
    return [NUMBERS.get(word, word) for word in re.findall(r"\w+(?:['’]\w+)?", text.lower())]


def distance(said, heard):
    """Words substituted, left out or added: the edit distance, a column of bits at a time (Myers, Hyyrö), so an
    hour's words take a moment."""
    if not said: return len(heard)
    every, top = (1 << len(said)) - 1, 1 << (len(said) - 1)
    places = {}
    for index, word in enumerate(said): places[word] = places.get(word, 0) | 1 << index
    up, down, score = every, 0, len(said)
    for word in heard:
        same = places.get(word, 0)
        across = same | down
        changed = ((((same & up) + up) & every) ^ up) | same
        gained, lost = down | (~(changed | up) & every), up & changed
        if gained & top: score += 1
        elif lost & top: score -= 1
        gained, lost = ((gained << 1) | 1) & every, (lost << 1) & every
        up, down = lost | (~(across | gained) & every), gained & across
    return score


def wer(said, heard):
    """Words wrong for each word said."""
    said, heard = words(said), words(heard)
    return distance(said, heard) / max(1, len(said))


def changes(said, heard):
    """What came out different, word by word: lost "a b", added "c", or changed "a" to "c"."""
    said, heard = words(said), words(heard)
    out = []
    for op, a, b, c, d in difflib.SequenceMatcher(None, said, heard, autojunk=False).get_opcodes():
        was, now = " ".join(said[a:b]), " ".join(heard[c:d])
        if op == "delete": out.append(f'lost "{was}"')
        elif op == "insert": out.append(f'added "{now}"')
        elif op == "replace": out.append(f'"{was}" to "{now}"')
    return out
