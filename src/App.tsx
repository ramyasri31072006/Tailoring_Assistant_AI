import React, { useEffect, useRef, useState } from 'react';
import {
  Code2,
  IndianRupee,
  LayoutDashboard,
  LogOut,
  Mic,
  PlusCircle,
  Square,
  Users,
} from 'lucide-react';
import { Session, SupabaseClient } from '@supabase/supabase-js';
import {
  CustomerModel,
  OrderModel,
  toLocalDateIso,
} from './types/tailor';
import { PriorityDashboard } from './components/PriorityDashboard';
import { OrderFormScreen } from './components/OrderFormScreen';
import { CustomerEditScreen } from './components/CustomerEditScreen';
import { IncomeDashboard } from './components/IncomeDashboard';
import { FlutterCodeModal } from './components/FlutterCodeModal';
import { SupabaseAuthScreen } from './components/SupabaseAuthScreen';
import { AgentApiError, interpretVoiceCommand } from './services/agentApi';
import { supabaseClient } from './services/supabaseClient';
import {
  loadTailorData,
  saveCustomer,
  saveOrder,
  saveOrderAndCustomer,
} from './services/supabaseRepository';
import {
  speakTelugu,
  startTeluguVoiceRecognition,
} from './services/voiceService';

type TabId = 'dashboard' | 'new_order' | 'customers' | 'income';

export default function App() {
  const [session, setSession] = useState<Session | null>(null);
  const [authLoading, setAuthLoading] = useState(true);
  const [authError, setAuthError] = useState<string | null>(null);
  const client = supabaseClient;

  useEffect(() => {
    if (!client) {
      setAuthLoading(false);
      return;
    }

    let active = true;
    client.auth
      .getSession()
      .then(({ data, error }) => {
        if (!active) return;
        if (error) throw error;
        setSession(data.session);
        setAuthLoading(false);
      })
      .catch((error: unknown) => {
        if (!active) return;
        console.error('Unable to load authentication session:', error);
        setAuthError('ఖాతా వివరాలను తెచ్చుకోలేకపోయాము. మళ్లీ ప్రయత్నించండి.');
        setAuthLoading(false);
      });

    const {
      data: { subscription },
    } = client.auth.onAuthStateChange((_event, nextSession) => {
      setSession(nextSession);
      setAuthError(null);
    });

    return () => {
      active = false;
      subscription.unsubscribe();
    };
  }, [client]);

  if (!client) {
    return (
      <main className="flex min-h-screen items-center justify-center bg-[#F8F7F4] p-6">
        <p className="max-w-lg rounded-xl border border-amber-300 bg-amber-50 p-5 text-sm text-amber-950">
          సేవా అనుసంధానం సిద్ధంగా లేదు. స్థానిక అమరికల్లో అవసరమైన వివరాలు జోడించి సేవను మళ్లీ ప్రారంభించండి.
        </p>
      </main>
    );
  }
  if (authLoading) {
    return <p className="p-8 text-center">సేవతో అనుసంధానమవుతున్నాము...</p>;
  }
  if (authError) {
    return (
      <main className="flex min-h-screen items-center justify-center bg-[#F8F7F4] p-6">
        <p role="alert" className="rounded-xl border border-red-300 bg-red-50 p-5 text-sm text-red-900">
          {authError}
        </p>
      </main>
    );
  }
  if (!session) return <SupabaseAuthScreen client={client} />;

  return (
    <TailorAssistantApp
      key={session.user.id}
      client={client}
      userId={session.user.id}
    />
  );
}

function TailorAssistantApp({
  client,
  userId,
}: {
  client: SupabaseClient;
  userId: string;
}) {
  const [activeTab, setActiveTab] = useState<TabId>('dashboard');
  const [flutterModalOpen, setFlutterModalOpen] = useState(false);
  const [orders, setOrders] = useState<OrderModel[]>([]);
  const [customers, setCustomers] = useState<CustomerModel[]>([]);
  const [dataLoading, setDataLoading] = useState(true);
  const [dataError, setDataError] = useState<string | null>(null);
  const [reloadToken, setReloadToken] = useState(0);

  const [customerSearchSeed, setCustomerSearchSeed] = useState('');
  const [globalListening, setGlobalListening] = useState(false);
  const [globalVoiceStatus, setGlobalVoiceStatus] = useState<string | null>(
    null
  );
  const globalStopRef = useRef<(() => void) | null>(null);
  const briefingTriggerRef = useRef<(() => void) | null>(null);
  const incomeSpeakTriggerRef = useRef<(() => void) | null>(null);

  const handleSignOut = async () => {
    const { error } = await client.auth.signOut();
    if (error) {
      console.error('Unable to sign out:', error);
      setGlobalVoiceStatus('ఖాతా నుంచి నిష్క్రమించలేకపోయాము.');
    }
  };

  useEffect(() => {
    let active = true;
    setDataLoading(true);
    setDataError(null);
    loadTailorData(client, userId)
      .then((data) => {
        if (!active) return;
        setOrders(data.orders);
        setCustomers(data.customers);
      })
      .catch((error: unknown) => {
        if (!active) return;
        console.error('Unable to load shop data:', error);
        setDataError('దుకాణ వివరాలను తెచ్చుకోలేకపోయాము.');
      })
      .finally(() => {
        if (active) setDataLoading(false);
      });
    return () => {
      active = false;
    };
  }, [client, userId, reloadToken]);

  const handleCompleteOrder = async (orderId: string) => {
    const todayIso = toLocalDateIso();
    const existing = orders.find((order) => order.id === orderId);
    if (!existing) throw new Error('ఎంచుకున్న ఆర్డర్ కనుగొనబడలేదు.');
    const completed: OrderModel = {
      ...existing,
      status: 'completed',
      completedAt: todayIso,
    };
    await saveOrder(client, userId, completed);
    setOrders((previous) =>
      previous.map((order) => (order.id === orderId ? completed : order))
    );
  };

  const handlePickupOrder = async (orderId: string) => {
    const existing = orders.find((order) => order.id === orderId);
    if (!existing) throw new Error('ఎంచుకున్న ఆర్డర్ కనుగొనబడలేదు.');
    if (existing.status !== 'completed') {
      throw new Error('కుట్టడం పూర్తయిన ఆర్డర్లనే తీసుకెళ్లినట్లు నమోదు చేయవచ్చు.');
    }
    if (existing.pickedUpAt) {
      throw new Error('ఈ ఆర్డర్ ఇప్పటికే తీసుకెళ్లినట్లు నమోదు చేయబడింది.');
    }
    const pickedUp: OrderModel = {
      ...existing,
      pickedUpAt: toLocalDateIso(),
    };
    await saveOrder(client, userId, pickedUp);
    setOrders((previous) =>
      previous.map((order) => (order.id === orderId ? pickedUp : order))
    );
  };

  const handleSaveOrder = async (order: OrderModel, relationLabel: string) => {
    const existing = customers.find((customer) => customer.phone === order.phone);
    const familyMembers = existing ? [...existing.familyMembers] : [];
    const memberIndex = familyMembers.findIndex(
      (member) => member.memberId === order.familyMemberId
    );
    if (memberIndex >= 0) {
      const member = familyMembers[memberIndex];
      familyMembers[memberIndex] = {
        ...member,
        name: order.customerName,
        savedGarments: [...order.garments, ...member.savedGarments],
      };
    } else {
      familyMembers.push({
        memberId: order.familyMemberId,
        name: order.customerName,
        relationLabel,
        savedGarments: order.garments,
      });
    }
    const customer: CustomerModel = {
      phone: order.phone,
      primaryContactName: existing?.primaryContactName ?? order.customerName,
      familyMembers,
      updatedAt: new Date().toISOString(),
    };

    await saveOrderAndCustomer(client, userId, order, customer);
    setOrders((previous) => [
      order,
      ...previous.filter((item) => item.id !== order.id),
    ]);
    setCustomers((previous) => {
      const withoutCurrent = previous.filter((item) => item.phone !== customer.phone);
      return [customer, ...withoutCurrent];
    });

    setActiveTab('dashboard');
  };

  const handleUpdateCustomer = async (updated: CustomerModel) => {
    await saveCustomer(client, userId, updated);
    setCustomers((previous) =>
      previous.map((customer) =>
        customer.phone === updated.phone ? updated : customer
      )
    );
  };

  const executeGlobalVoiceCommand = async (spokenText: string) => {
    if (!spokenText.trim()) return;
    setGlobalVoiceStatus(`“${spokenText}” — అర్థం చేసుకుంటున్నాము...`);
    try {
      const pending = orders.filter((o) => o.status === 'pending');
      const result = await interpretVoiceCommand(spokenText, pending);
      setGlobalVoiceStatus(result.teluguConfirmation);

      if (result.intent === 'complete_order' && result.orderId) {
        await handleCompleteOrder(result.orderId);
        setActiveTab('dashboard');
      } else if (result.intent === 'open_new_order') {
        setActiveTab('new_order');
      } else if (result.intent === 'speak_income') {
        setActiveTab('income');
        setTimeout(() => incomeSpeakTriggerRef.current?.(), 150);
      } else if (result.intent === 'speak_briefing') {
        setActiveTab('dashboard');
        setTimeout(() => briefingTriggerRef.current?.(), 150);
      } else if (result.intent === 'search_customer') {
        setCustomerSearchSeed(result.searchQuery);
        setActiveTab('customers');
      }

      if (result.teluguConfirmation) {
        await speakTelugu(result.teluguConfirmation);
      }
    } catch (err) {
      console.error('Unable to process voice command:', err);
      setGlobalVoiceStatus(
        err instanceof AgentApiError && err.status === 429
          ? 'కృత్రిమ మేధ సేవ పరిమితి పూర్తయింది. కొంతసేపటి తర్వాత మళ్లీ ప్రయత్నించండి.'
          : 'మాటల ఆదేశాన్ని అమలు చేయలేకపోయాము.'
      );
    }
  };

  const toggleGlobalMic = () => {
    if (globalListening) {
      globalStopRef.current?.();
      setGlobalListening(false);
      return;
    }

    setGlobalListening(true);
    setGlobalVoiceStatus('వినబడుతోంది... ఉదాహరణకు: "పూర్తయింది", "కొత్త ఆర్డర్", "ఆదాయం చెప్పు"');
    let latest = '';
    let processed = false;
    const processOnce = (text: string) => {
      if (processed || !text.trim()) return;
      processed = true;
      setGlobalListening(false);
      void executeGlobalVoiceCommand(text);
    };

    globalStopRef.current = startTeluguVoiceRecognition({
      onTranscript: (text, isFinal) => {
        latest = text;
        setGlobalVoiceStatus(`“${text}”`);
        if (isFinal) {
          processOnce(text);
        }
      },
      onError: (msg) => {
        processed = true;
        console.error('Voice recognition error:', msg);
        setGlobalVoiceStatus('మాటలను వినలేకపోయాము. మళ్లీ ప్రయత్నించండి.');
        setGlobalListening(false);
      },
      onEnd: () => {
        setGlobalListening(false);
        processOnce(latest);
      },
    });
  };

  const navItems: Array<{
    id: TabId;
    telugu: string;
    icon: React.ReactNode;
  }> = [
    {
      id: 'dashboard',
      telugu: 'ప్రాధాన్యత',
      icon: <LayoutDashboard className="h-5 w-5" />,
    },
    {
      id: 'new_order',
      telugu: 'కొత్త ఆర్డర్',
      icon: <PlusCircle className="h-5 w-5" />,
    },
    {
      id: 'customers',
      telugu: 'కస్టమర్లు',
      icon: <Users className="h-5 w-5" />,
    },
    {
      id: 'income',
      telugu: 'ఆదాయం',
      icon: <IndianRupee className="h-5 w-5" />,
    },
  ];

  if (dataLoading) {
    return     <p className="p-8 text-center">దుకాణ వివరాలు తెస్తున్నాము...</p>;
  }
  if (dataError) {
    return (
      <main className="flex min-h-screen items-center justify-center bg-[#F8F7F4] p-6">
        <div className="max-w-lg space-y-3 rounded-xl border border-red-300 bg-red-50 p-5 text-sm text-red-900">
          <p role="alert">దుకాణ వివరాలను తెచ్చుకోలేకపోయాము: {dataError}</p>
          <button
            type="button"
            onClick={() => setReloadToken((token) => token + 1)}
            className="rounded-lg bg-red-800 px-3 py-2 font-bold text-white"
          >
            మళ్లీ ప్రయత్నించండి
          </button>
        </div>
      </main>
    );
  }

  return (
    <div className="min-h-screen bg-[#F8F7F4] text-[#141824] pb-24 md:pb-12">
      {/* ఎగువ పట్టీ */}
      <header className="sticky top-0 z-30 border-b border-slate-200 bg-white/95 backdrop-blur-md">
        <div className="mx-auto flex h-14 max-w-6xl items-center justify-between gap-8 px-4 sm:px-6">
          <a
            href="#top"
            onClick={(e) => {
              e.preventDefault();
              setActiveTab('dashboard');
            }}
            className="font-telugu text-lg font-bold tracking-tight text-[#141824] whitespace-nowrap shrink-0"
          >
            టైలర్ అసిస్టెంట్
          </a>

          <nav className="hidden md:flex items-center gap-6">
            {navItems.map((item) => {
              const active = activeTab === item.id;
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => setActiveTab(item.id)}
                  className={`py-1.5 text-sm font-semibold transition-colors whitespace-nowrap shrink-0 border-b-2 ${
                    active
                      ? 'border-[#1E3A8A] text-[#1E3A8A]'
                      : 'border-transparent text-slate-600 hover:text-[#141824]'
                  }`}
                >
                  {item.telugu}
                </button>
              );
            })}
          </nav>

          <div className="flex items-center shrink-0">
            <button
              type="button"
              onClick={handleSignOut}
              className="mr-2 flex min-h-[40px] items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-xs font-bold text-slate-600 hover:bg-slate-100"
            >
              <LogOut className="h-4 w-4" />
              <span>నిష్క్రమించండి</span>
            </button>
            <button
              type="button"
              onClick={() => setFlutterModalOpen(true)}
              className="flex min-h-[40px] items-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3.5 py-1.5 text-xs font-bold text-[#141824] hover:bg-slate-50 whitespace-nowrap shrink-0"
            >
              <Code2 className="h-4 w-4 text-[#1E3A8A]" />
              <span>మొబైల్ అనువర్తన మూల సంకేతం</span>
            </button>
          </div>
        </div>
      </header>

      {/* ప్రధాన భాగం */}
      <main className="mx-auto max-w-6xl px-4 py-5 sm:px-6 sm:py-7">
        {globalVoiceStatus && (
          <div className="mb-4 flex flex-wrap items-center justify-between gap-2 rounded-xl border border-indigo-200 bg-indigo-50 px-4 py-2.5 text-sm font-semibold text-indigo-950">
            <span>{globalVoiceStatus}</span>
            <button
              type="button"
              onClick={() => setGlobalVoiceStatus(null)}
              className="text-xs font-bold text-indigo-700 hover:underline"
            >
              మూసివేయి
            </button>
          </div>
        )}

        {activeTab === 'dashboard' && (
          <PriorityDashboard
            orders={orders}
            onCompleteOrder={handleCompleteOrder}
            onPickupOrder={handlePickupOrder}
            briefingTriggerRef={briefingTriggerRef}
          />
        )}

        {activeTab === 'new_order' && (
          <OrderFormScreen
            customers={customers}
            onSaveOrder={handleSaveOrder}
          />
        )}

        {activeTab === 'customers' && (
          <CustomerEditScreen
            customers={customers}
            initialSearchQuery={customerSearchSeed}
            onUpdateCustomer={handleUpdateCustomer}
          />
        )}

        {activeTab === 'income' && (
          <IncomeDashboard
            orders={orders}
            speakTriggerRef={incomeSpeakTriggerRef}
          />
        )}
      </main>

      {/* మాటల సహాయక బటన్ */}
      <div className="fixed bottom-20 right-4 z-30 md:bottom-6 md:right-6">
        <button
          type="button"
          onClick={toggleGlobalMic}
          className={`flex min-h-[54px] items-center gap-2 rounded-2xl px-4 py-3 text-sm font-bold text-white shadow-lg transition-transform active:scale-95 ${
            globalListening
              ? 'bg-red-600 hover:bg-red-700'
              : 'bg-[#1E3A8A] hover:bg-[#172D6E]'
          }`}
        >
          {globalListening ? (
            <Square className="h-5 w-5 animate-pulse fill-current" />
          ) : (
            <Mic className="h-5 w-5" />
          )}
          <span className="whitespace-nowrap">
            {globalListening ? 'వినబడుతోంది...' : 'మాట్లాడండి'}
          </span>
        </button>
      </div>

      {/* దిగువ నావిగేషన్ */}
      <nav
        aria-label="క్రింది నావిగేషన్"
        className="fixed bottom-0 left-0 right-0 z-40 grid h-16 grid-cols-4 items-center border-t border-slate-200 bg-white/95 backdrop-blur-md md:hidden"
      >
        {navItems.map((item) => {
          const active = activeTab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => setActiveTab(item.id)}
              className={`flex h-full flex-col items-center justify-center gap-0.5 px-1 transition-colors ${
                active ? 'text-[#1E3A8A]' : 'text-slate-600'
              }`}
            >
              {item.icon}
              <span className="font-telugu text-[10px] font-bold leading-tight truncate max-w-full">
                {item.telugu}
              </span>
            </button>
          );
        })}
      </nav>

      <FlutterCodeModal
        open={flutterModalOpen}
        onClose={() => setFlutterModalOpen(false)}
      />
    </div>
  );
}
