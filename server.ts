import 'dotenv/config';
import express, { Response } from 'express';
import path from 'path';
import { fileURLToPath } from 'url';
import { createServer as createViteServer } from 'vite';
import { GoogleGenAI, Type, ThinkingLevel } from '@google/genai';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const PORT = Number(process.env.PORT) || 3000;

function reportAgentError(
  res: Response,
  error: unknown,
  context: string,
  fallbackMessage: string
) {
  console.error(`${context}:`, error);
  const detail = error instanceof Error ? error.message : String(error);
  if (/RESOURCE_EXHAUSTED|\b429\b/i.test(detail)) {
    return res.status(429).json({
      error: 'The AI request limit has been reached. Please try again later.',
    });
  }
  if (/GEMINI_API_KEY is not configured/i.test(detail)) {
    return res.status(503).json({ error: 'The AI service is not configured.' });
  }
  return res.status(500).json({ error: fallbackMessage });
}

function getGeminiClient(): GoogleGenAI {
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) {
    throw new Error('GEMINI_API_KEY is not configured in environment secrets.');
  }
  return new GoogleGenAI({
    apiKey,
    httpOptions: {
      headers: {
        'User-Agent': 'aistudio-build',
      },
    },
  });
}

async function startServer() {
  const app = express();
  app.use(express.json({ limit: '8mb' }));

  app.get('/api/health', (_req, res) => {
    res.json({ ok: true });
  });

  // 1. Parse natural spoken Telugu/English deadline phrase into ISO Date
  app.post('/api/agent/parse-deadline', async (req, res) => {
    try {
      const { spokenText, referenceDateIso } = req.body as {
        spokenText?: string;
        referenceDateIso?: string;
      };
      if (!spokenText || !spokenText.trim()) {
        return res.status(400).json({ error: 'Spoken deadline text is required.' });
      }

      const ai = getGeminiClient();
      const todayIso = referenceDateIso || new Date().toISOString().split('T')[0];

      const response = await ai.models.generateContent({
        model: 'gemini-4-hydrogen',
        contents: `Reference today's date (YYYY-MM-DD): ${todayIso}
Spoken Telugu/English deadline input from tailor: "${spokenText}"

Convert the spoken phrase (e.g., "3 రోజుల్లో", "రేపు", "ఎల్లుండి", "వచ్చే ఆదివారం", "in 4 days", "today evening") into an exact YYYY-MM-DD delivery date relative to ${todayIso}. Also produce a brief natural Telugu confirmation (e.g., "డెలివరీ తేదీ డిసెంబర్ 4కు సెట్ చేయబడింది").`,
        config: {
          thinkingConfig: { thinkingLevel: ThinkingLevel.LOW },
          responseMimeType: 'application/json',
          responseSchema: {
            type: Type.OBJECT,
            properties: {
              deadlineIso: {
                type: Type.STRING,
                description: 'Calculated delivery date in YYYY-MM-DD format.',
              },
              daysFromToday: {
                type: Type.INTEGER,
                description: 'Number of days from the reference date.',
              },
              teluguConfirmation: {
                type: Type.STRING,
                description: 'Short confirmation sentence in Telugu script.',
              },
              englishConfirmation: {
                type: Type.STRING,
                description: 'Short confirmation sentence in English.',
              },
            },
            required: [
              'deadlineIso',
              'daysFromToday',
              'teluguConfirmation',
              'englishConfirmation',
            ],
          },
        },
      });

      const parsed = JSON.parse((response.text ?? '{}').trim());
      return res.json(parsed);
    } catch (error) {
      return reportAgentError(
        res,
        error,
        'parse-deadline error',
        'Failed to parse deadline.'
      );
    }
  });

  // 2. Parse single or multi-garment spoken Telugu/English tailoring command
  app.post('/api/agent/parse-garment', async (req, res) => {
    try {
      const { spokenText, defaultCategory } = req.body as {
        spokenText?: string;
        defaultCategory?: 'new_stitching' | 'alteration';
      };
      if (!spokenText || !spokenText.trim()) {
        return res.status(400).json({ error: 'Spoken garment input is required.' });
      }

      const ai = getGeminiClient();

      const response = await ai.models.generateContent({
        model: 'gemini-4-hydrogen',
        contents: `You are an expert Telugu & English tailor shop assistant in Andhra Pradesh / Telangana.
Default order category if not clear: ${defaultCategory || 'new_stitching'}.
Spoken command from tailor: "${spokenText}"

Split the input into one or more separate garment items if multiple garments are mentioned (for example "1 blouse boat neck 650, 2 dress anarkali 900" or "ఇంకో డ్రెస్ అనార్కలీ మోడల్ 850 రూపాయలు").
Write all returned garment names and Telugu replies in Telugu script only, without English words.
Detect if the customer gave a sample garment ("పాత బట్ట ఇచ్చారు" / "sample given" / "old dress").
Extract any spoken measurements (chest, waist, length, sleeve in inches).
Extract price in INR if mentioned (0 if not mentioned).
Identify alteration type if it is an alteration (Zip Change, Tightening, Fall & Pico, Length Hemming, or custom).`,
        config: {
          thinkingConfig: { thinkingLevel: ThinkingLevel.LOW },
          responseMimeType: 'application/json',
          responseSchema: {
            type: Type.OBJECT,
            properties: {
              garments: {
                type: Type.ARRAY,
                items: {
                  type: Type.OBJECT,
                  properties: {
                    garmentTypeAndModel: {
                      type: Type.STRING,
                      description:
                          'Garment and design name written only in Telugu script.',
                    },
                    category: {
                      type: Type.STRING,
                      description: 'Either "new_stitching" or "alteration".',
                    },
                    alterationType: {
                      type: Type.STRING,
                      description:
                        'Empty string if new_stitching, otherwise e.g. "Zip Change", "Tightening", "Fall & Pico", "Length Hemming".',
                    },
                    useSampleGarment: {
                      type: Type.BOOLEAN,
                      description: 'True if customer provided an old sample garment.',
                    },
                    chest: { type: Type.STRING },
                    waist: { type: Type.STRING },
                    length: { type: Type.STRING },
                    sleeve: { type: Type.STRING },
                    price: {
                      type: Type.NUMBER,
                      description: 'Price in Indian Rupees (0 if unspecified).',
                    },
                  },
                  required: [
                    'garmentTypeAndModel',
                    'category',
                    'alterationType',
                    'useSampleGarment',
                    'chest',
                    'waist',
                    'length',
                    'sleeve',
                    'price',
                  ],
                },
              },
              teluguReply: {
                type: Type.STRING,
                description:
                  'Natural spoken Telugu confirmation summarizing the added garment(s).',
              },
            },
            required: ['garments', 'teluguReply'],
          },
        },
      });

      const parsed = JSON.parse((response.text ?? '{}').trim());
      return res.json(parsed);
    } catch (error) {
      return reportAgentError(
        res,
        error,
        'parse-garment error',
        'Failed to parse garment voice input.'
      );
    }
  });

  // 3. Generate Morning Agentic Telugu Voice Briefing
  app.post('/api/agent/morning-briefing', async (req, res) => {
    try {
      const { urgentOrders, totalPendingCount } = req.body as {
        urgentOrders?: Array<{
          customerName: string;
          familyMemberName: string;
          garmentsSummary: string;
          daysRemaining: number;
          category: string;
          totalPrice: number;
        }>;
        totalPendingCount?: number;
      };

      const ai = getGeminiClient();

      const response = await ai.models.generateContent({
        model: 'gemini-4-hydrogen',
        contents: `Create a warm, clear morning briefing in spoken Telugu (for text-to-speech playback) and an English summary for a local tailor in Andhra Pradesh / Telangana.
Total pending orders: ${totalPendingCount ?? 0}
Urgent / priority orders list:
${JSON.stringify(urgentOrders ?? [], null, 2)}

Keep the Telugu script concise (2-4 short sentences), easy to understand aloud, mentioning overdue or due-today customer names and pending alterations first.`,
        config: {
          thinkingConfig: { thinkingLevel: ThinkingLevel.LOW },
          responseMimeType: 'application/json',
          responseSchema: {
            type: Type.OBJECT,
            properties: {
              teluguSpeech: {
                type: Type.STRING,
                description: 'Clear spoken Telugu morning summary.',
              },
              englishSummary: {
                type: Type.STRING,
                description: 'Concise English translation of the briefing.',
              },
            },
            required: ['teluguSpeech', 'englishSummary'],
          },
        },
      });

      const parsed = JSON.parse((response.text ?? '{}').trim());
      return res.json(parsed);
    } catch (error) {
      return reportAgentError(
        res,
        error,
        'morning-briefing error',
        'Failed to generate morning briefing.'
      );
    }
  });

  // 4. Interpret global voice command ("పూర్తయింది", "ఆదాయం చెప్పు", etc.)
  app.post('/api/agent/voice-command', async (req, res) => {
    try {
      const { spokenText, activeOrders } = req.body as {
        spokenText?: string;
        activeOrders?: Array<{
          id: string;
          customerName: string;
          familyMemberName: string;
          garmentsSummary: string;
          phone: string;
          daysRemaining: number;
        }>;
      };

      if (!spokenText || !spokenText.trim()) {
        return res.status(400).json({ error: 'Spoken command text is required.' });
      }

      const ai = getGeminiClient();

      const response = await ai.models.generateContent({
        model: 'gemini-4-hydrogen',
        contents: `You are an agentic voice controller for a Telugu Tailor Shop app.
Spoken command: "${spokenText}"
Active pending orders (sorted by urgency, index 0 is highest priority):
${JSON.stringify(activeOrders ?? [], null, 2)}

Determine the tailor's intent:
- "complete_order": If the tailor says "పూర్తయింది", "finished", "complete", or mentions a customer/garment being done. Match the best orderId from activeOrders (if they just say "పూర్తయింది" without a name, pick the top urgent orderId index 0 if one exists).
- "open_new_order": If they want to add a new order ("కొత్త ఆర్డర్", "new order", "add order").
- "speak_income": If they ask about earnings/income ("ఆదాయం చెప్పు", "ఈరోజు ఎంత వచ్చింది", "income").
- "speak_briefing": If they ask for today's urgent orders or morning briefing ("ఈరోజు పనులు", "ఉదయం వివరాలు", "briefing").
- "search_customer": If they ask to find/edit a customer ("కస్టమర్", "లక్ష్మి వివరాలు", or a phone number).
- "unknown": If unclear.`,
        config: {
          thinkingConfig: { thinkingLevel: ThinkingLevel.LOW },
          responseMimeType: 'application/json',
          responseSchema: {
            type: Type.OBJECT,
            properties: {
              intent: {
                type: Type.STRING,
                description:
                  'One of: complete_order, open_new_order, speak_income, speak_briefing, search_customer, unknown',
              },
              orderId: {
                type: Type.STRING,
                description: 'Matched order ID if intent is complete_order, else empty string.',
              },
              searchQuery: {
                type: Type.STRING,
                description: 'Customer name or phone if intent is search_customer, else empty string.',
              },
              teluguConfirmation: {
                type: Type.STRING,
                description: 'Short spoken Telugu confirmation of the action taken.',
              },
            },
            required: ['intent', 'orderId', 'searchQuery', 'teluguConfirmation'],
          },
        },
      });

      const parsed = JSON.parse((response.text ?? '{}').trim());
      return res.json(parsed);
    } catch (error) {
      return reportAgentError(
        res,
        error,
        'voice-command error',
        'Failed to interpret voice command.'
      );
    }
  });

  const isProd = process.env.NODE_ENV === 'production';
  if (!isProd) {
    const vite = await createViteServer({
      server: { middlewareMode: true },
      appType: 'spa',
    });
    app.use(vite.middlewares);
  } else {
    const distPath = path.resolve(__dirname, 'dist');
    app.use(express.static(distPath));
    app.get('*', (_req, res) => {
      res.sendFile(path.join(distPath, 'index.html'));
    });
  }

  app.listen(PORT, '0.0.0.0', () => {
    console.log(`Server listening on http://0.0.0.0:${PORT}`);
  });
}

startServer();
