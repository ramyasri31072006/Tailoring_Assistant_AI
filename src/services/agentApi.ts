import {
  GarmentItem,
  OrderCategory,
  OrderModel,
  getDaysRemaining,
  getOrderTotalPrice,
  toLocalDateIso,
} from '../types/tailor';
import { apiUrl } from './apiConfig';

export interface ParsedDeadlineResponse {
  deadlineIso: string;
  daysFromToday: number;
  teluguConfirmation: string;
  englishConfirmation: string;
}

export interface ParsedGarmentsResponse {
  garments: GarmentItem[];
  teluguReply: string;
}

export interface MorningBriefingResponse {
  teluguSpeech: string;
  englishSummary: string;
}

export interface VoiceCommandResponse {
  intent: 'complete_order' | 'open_new_order' | 'speak_income' | 'speak_briefing' | 'search_customer' | 'unknown';
  orderId: string;
  searchQuery: string;
  teluguConfirmation: string;
}

export class AgentApiError extends Error {
  constructor(
    message: string,
    readonly status: number
  ) {
    super(message);
    this.name = 'AgentApiError';
  }
}

async function postJson<T>(url: string, body: unknown): Promise<T> {
  const res = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  const responseText = await res.text();
  let data: { error?: string };
  try {
    data = responseText ? JSON.parse(responseText) : {};
  } catch {
    if (!res.ok) {
      throw new AgentApiError(`Request failed (${res.status})`, res.status);
    }
    throw new Error('The agent service returned an invalid response.');
  }
  if (!res.ok) {
    throw new AgentApiError(
      data?.error || `Request failed (${res.status})`,
      res.status
    );
  }
  return data as T;
}

export async function parseDeadlineWithAgent(spokenText: string): Promise<ParsedDeadlineResponse> {
  const referenceDateIso = toLocalDateIso();
  return postJson<ParsedDeadlineResponse>(apiUrl('/api/agent/parse-deadline'), {
    spokenText,
    referenceDateIso,
  });
}

export async function parseGarmentsWithAgent(
  spokenText: string,
  defaultCategory: OrderCategory
): Promise<ParsedGarmentsResponse> {
  const raw = await postJson<{
    garments: Array<{
      garmentTypeAndModel: string;
      category: string;
      alterationType: string;
      useSampleGarment: boolean;
      chest: string;
      waist: string;
      length: string;
      sleeve: string;
      price: number;
    }>;
    teluguReply: string;
  }>(apiUrl('/api/agent/parse-garment'), { spokenText, defaultCategory });

  const rawGarments = raw.garments || [];
  const mapped: GarmentItem[] = rawGarments.map((g, i) => {
    const name = g.garmentTypeAndModel?.trim();
    return {
      id: `g_${Date.now()}_${i}`,
      garmentTypeAndModel:
        rawGarments.length === 1 && (!name || name === 'బట్ట')
          ? spokenText.trim()
          : name || spokenText,
      useSampleGarment: Boolean(g.useSampleGarment),
      measurements: {
        chest: g.chest || '',
        waist: g.waist || '',
        length: g.length || '',
        sleeve: g.sleeve || '',
      },
      price: Number(g.price) || 0,
      alterationType: g.alterationType || undefined,
    };
  });

  return {
    garments: mapped,
    teluguReply: raw.teluguReply || 'బట్ట వివరాలు జతచేయబడ్డాయి.',
  };
}

export async function generateMorningBriefing(orders: OrderModel[]): Promise<MorningBriefingResponse> {
  const pending = orders.filter((o) => o.status === 'pending');
  const urgentOrders = pending
    .slice()
    .sort((a, b) => a.deadlineDate.localeCompare(b.deadlineDate))
    .slice(0, 6)
    .map((o) => ({
      customerName: o.customerName,
      familyMemberName: o.customerName,
      garmentsSummary: o.garments.map((g) => g.garmentTypeAndModel).join(', '),
      daysRemaining: getDaysRemaining(o.deadlineDate),
      category: o.category,
      totalPrice: getOrderTotalPrice(o),
    }));

  return postJson<MorningBriefingResponse>(apiUrl('/api/agent/morning-briefing'), {
    urgentOrders,
    totalPendingCount: pending.length,
  });
}

export async function interpretVoiceCommand(
  spokenText: string,
  pendingOrders: OrderModel[]
): Promise<VoiceCommandResponse> {
  const activeOrders = pendingOrders
    .slice()
    .sort((a, b) => a.deadlineDate.localeCompare(b.deadlineDate))
    .map((o) => ({
      id: o.id,
      customerName: o.customerName,
      familyMemberName: o.customerName,
      garmentsSummary: o.garments.map((g) => g.garmentTypeAndModel).join(', '),
      phone: o.phone,
      daysRemaining: getDaysRemaining(o.deadlineDate),
    }));

  return postJson<VoiceCommandResponse>(apiUrl('/api/agent/voice-command'), {
    spokenText,
    activeOrders,
  });
}
