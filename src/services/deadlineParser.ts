export interface ParsedRelativeDeadline {
  deadlineIso: string;
  teluguConfirmation: string;
}

const TELUGU_NUMBERS: Record<string, number> = {
  ఒకటి: 1,
  ఒక: 1,
  రెండు: 2,
  మూడు: 3,
  నాలుగు: 4,
  ఐదు: 5,
  అయిదు: 5,
  ఆరు: 6,
  ఏడు: 7,
  ఎనిమిది: 8,
  తొమ్మిది: 9,
  పది: 10,
  పదకొండు: 11,
  పన్నెండు: 12,
  పదమూడు: 13,
  పద్నాలుగు: 14,
  పదిహేను: 15,
  పదహారు: 16,
  పదిహేడు: 17,
  పద్దెనిమిది: 18,
  పద్ధెనిమిది: 18,
  పంతొమ్మిది: 19,
  ఇరవై: 20,
  ముప్పై: 30,
  నలభై: 40,
  యాభై: 50,
  అరవై: 60,
  డెబ్బై: 70,
  ఎనభై: 80,
  తొంభై: 90,
  వంద: 100,
};

const TELUGU_DIGITS: Record<string, string> = {
  '౦': '0',
  '౧': '1',
  '౨': '2',
  '౩': '3',
  '౪': '4',
  '౫': '5',
  '౬': '6',
  '౭': '7',
  '౮': '8',
  '౯': '9',
};

function normalizeText(text: string): string {
  return text
    .normalize('NFC')
    .toLowerCase()
    .replace(/[౦-౯]/g, (digit) => TELUGU_DIGITS[digit] ?? digit)
    .replace(/[.,!?]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function parseNumber(text: string): number | null {
  const digitMatch = text.match(/\d+/);
  if (digitMatch) return Number(digitMatch[0]);

  const tokens = text.split(/\s+/);
  let total = 0;
  let found = false;
  for (const token of tokens) {
    const value = TELUGU_NUMBERS[token];
    if (value === undefined) continue;
    total += value;
    found = true;
  }
  return found ? total : null;
}

function localDateIso(date: Date): string {
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
}

export function parseRelativeDeadline(
  spokenText: string,
  referenceDate = new Date()
): ParsedRelativeDeadline | null {
  const text = normalizeText(spokenText);
  if (!text) return null;

  let days: number | null = null;
  if (/(ఎల్లుండి|మరునాడు|day after tomorrow)/.test(text)) {
    days = 2;
  } else if (/(రేపు|రేపటికి|tomorrow)/.test(text)) {
    days = 1;
  } else if (/(ఈ రోజు|ఈరోజు|today)/.test(text)) {
    days = 0;
  } else if (/(వచ్చే వారం|తర్వాతి వారం|next week)/.test(text)) {
    days = 7;
  } else {
    const unitMatch = text.match(
      /(రోజు(?:లు|ల్లో|లకు)?|రోజుల|వారం(?:లు|ల్లో|లకు|లో|కి)?|వారాల|\bdays?\b|\bweeks?\b)/
    );
    if (unitMatch?.index !== undefined) {
      const count = parseNumber(text.slice(0, unitMatch.index));
      if (count !== null) {
        days = count * (/(వారం|వారాల|weeks?)/.test(unitMatch[0]) ? 7 : 1);
      }
    }
  }

  if (days === null || !Number.isSafeInteger(days) || days < 0 || days > 3650) {
    return null;
  }

  const dueDate = new Date(
    referenceDate.getFullYear(),
    referenceDate.getMonth(),
    referenceDate.getDate() + days
  );
  const iso = localDateIso(dueDate);
  const day = String(dueDate.getDate()).padStart(2, '0');
  const month = String(dueDate.getMonth() + 1).padStart(2, '0');
  return {
    deadlineIso: iso,
    teluguConfirmation: `గడువు తేదీ ${day}/${month}/${dueDate.getFullYear()}గా సెట్ చేయబడింది.`,
  };
}
