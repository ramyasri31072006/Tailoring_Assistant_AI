import React, { useEffect, useRef, useState } from 'react';
import {
  Code2,
  IndianRupee,
  LayoutDashboard,
  Mic,
  PlusCircle,
  Square,
  Users,
} from 'lucide-react';
import { INITIAL_CUSTOMERS, INITIAL_ORDERS } from './data/seedData';
import {
  CustomerModel,
  OrderModel,
  getOrderTotalPrice,
} from './types/tailor';
import { PriorityDashboard } from './components/PriorityDashboard';
import { OrderFormScreen } from './components/OrderFormScreen';
import { CustomerEditScreen } from './components/CustomerEditScreen';
import { IncomeDashboard } from './components/IncomeDashboard';
import { FlutterCodeModal } from './components/FlutterCodeModal';
import { interpretVoiceCommand } from './services/agentApi';
import {
  speakTelugu,
  startTeluguVoiceRecognition,
} from './services/voiceService';

type TabId = 'dashboard' | 'new_order' | 'customers' | 'income';

const STORAGE_ORDERS_KEY = 'telugu_tailor_orders_v1';
const STORAGE_CUSTOMERS_KEY = 'telugu_tailor_customers_v1';

export default function App() {
  const [activeTab, setActiveTab] = useState<TabId>('dashboard');
  const [flutterModalOpen, setFlutterModalOpen] = useState(false);

  const [orders, setOrders] = useState<OrderModel[]>(() => {
    try {
      const saved = localStorage.getItem(STORAGE_ORDERS_KEY);
      if (saved) return JSON.parse(saved) as OrderModel[];
    } catch {
      // ignore storage read error
    }
    return INITIAL_ORDERS;
  });

  const [customers, setCustomers] = useState<CustomerModel[]>(() => {
    try {
      const saved = localStorage.getItem(STORAGE_CUSTOMERS_KEY);
      if (saved) return JSON.parse(saved) as CustomerModel[];
    } catch {
      // ignore storage read error
    }
    return INITIAL_CUSTOMERS;
  });

  const [customerSearchSeed, setCustomerSearchSeed] = useState('');
  const [globalListening, setGlobalListening] = useState(false);
  const [globalVoiceStatus, setGlobalVoiceStatus] = useState<string | null>(
    null
  );
  const globalStopRef = useRef<(() => void) | null>(null);
  const briefingTriggerRef = useRef<(() => void) | null>(null);
  const incomeSpeakTriggerRef = useRef<(() => void) | null>(null);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_ORDERS_KEY, JSON.stringify(orders));
    } catch {
      // ignore quota error
    }
  }, [orders]);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_CUSTOMERS_KEY, JSON.stringify(customers));
    } catch {
      // ignore quota error
    }
  }, [customers]);

  const handleCompleteOrder = (orderId: string) => {
    const todayIso = new Date().toISOString().split('T')[0];
    setOrders((prev) =>
      prev.map((o) =>
        o.id === orderId
          ? {
              ...o,
              status: 'completed',
              completedAt: todayIso,
              paidAmount: getOrderTotalPrice(o),
            }
          : o
      )
    );
  };

  const handleSaveOrder = (order: OrderModel, relationLabel: string) => {
    setOrders((prev) => [order, ...prev]);

    setCustomers((prev) => {
      const existingIdx = prev.findIndex((c) => c.phone === order.phone);
      if (existingIdx >= 0) {
        const existing = prev[existingIdx];
        const memberIdx = existing.familyMembers.findIndex(
          (m) => m.memberId === order.familyMemberId
        );
        const updatedMembers = [...existing.familyMembers];
        if (memberIdx >= 0) {
          const member = updatedMembers[memberIdx];
          updatedMembers[memberIdx] = {
            ...member,
            name: order.customerName,
            savedGarments: [...order.garments, ...member.savedGarments],
          };
        } else {
          updatedMembers.push({
            memberId: order.familyMemberId,
            name: order.customerName,
            relationLabel,
            savedGarments: order.garments,
          });
        }
        const copy = [...prev];
        copy[existingIdx] = {
          ...existing,
          familyMembers: updatedMembers,
          updatedAt: new Date().toISOString(),
        };
        return copy;
      }

      return [
        {
          phone: order.phone,
          primaryContactName: order.customerName,
          updatedAt: new Date().toISOString(),
          familyMembers: [
            {
              memberId: order.familyMemberId,
              name: order.customerName,
              relationLabel,
              savedGarments: order.garments,
            },
          ],
        },
        ...prev,
      ];
    });

    setActiveTab('dashboard');
  };

  const handleUpdateCustomer = (updated: CustomerModel) => {
    setCustomers((prev) =>
      prev.map((c) => (c.phone === updated.phone ? updated : c))
    );
  };

  const executeGlobalVoiceCommand = async (spokenText: string) => {
    if (!spokenText.trim()) return;
    setGlobalVoiceStatus(`“${spokenText}” — AI విశ్లేషిస్తోంది...`);
    try {
      const pending = orders.filter((o) => o.status === 'pending');
      const result = await interpretVoiceCommand(spokenText, pending);
      setGlobalVoiceStatus(result.teluguConfirmation);

      if (result.intent === 'complete_order' && result.orderId) {
        handleCompleteOrder(result.orderId);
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
      setGlobalVoiceStatus(
        err instanceof Error ? err.message : 'Unable to process voice command.'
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
    setGlobalVoiceStatus('వినబడుతోంది... ("పూర్తయింది", "కొత్త ఆర్డర్", "ఆదాయం చెప్పు")');
    let latest = '';

    globalStopRef.current = startTeluguVoiceRecognition({
      onTranscript: (text, isFinal) => {
        latest = text;
        setGlobalVoiceStatus(`“${text}”`);
        if (isFinal) {
          setGlobalListening(false);
          executeGlobalVoiceCommand(text);
        }
      },
      onError: (msg) => {
        setGlobalVoiceStatus(msg);
        setGlobalListening(false);
      },
      onEnd: () => {
        setGlobalListening(false);
        if (latest.trim()) {
          executeGlobalVoiceCommand(latest);
        }
      },
    });
  };

  const navItems: Array<{
    id: TabId;
    telugu: string;
    english: string;
    icon: React.ReactNode;
  }> = [
    {
      id: 'dashboard',
      telugu: 'ప్రాధాన్యత',
      english: 'Priority',
      icon: <LayoutDashboard className="h-5 w-5" />,
    },
    {
      id: 'new_order',
      telugu: 'కొత్త ఆర్డర్',
      english: 'New Order',
      icon: <PlusCircle className="h-5 w-5" />,
    },
    {
      id: 'customers',
      telugu: 'కస్టమర్లు',
      english: 'Customers',
      icon: <Users className="h-5 w-5" />,
    },
    {
      id: 'income',
      telugu: 'ఆదాయం',
      english: 'Income',
      icon: <IndianRupee className="h-5 w-5" />,
    },
  ];

  return (
    <div className="min-h-screen bg-[#F8F7F4] text-[#141824] pb-24 md:pb-12">
      {/* Three-Zone Top Bar */}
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
                  {item.telugu} · {item.english}
                </button>
              );
            })}
          </nav>

          <div className="flex items-center shrink-0">
            <button
              type="button"
              onClick={() => setFlutterModalOpen(true)}
              className="flex min-h-[40px] items-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3.5 py-1.5 text-xs font-bold text-[#141824] hover:bg-slate-50 whitespace-nowrap shrink-0"
            >
              <Code2 className="h-4 w-4 text-[#1E3A8A]" />
              <span>Flutter Code</span>
            </button>
          </div>
        </div>
      </header>

      {/* Main Content Container */}
      <main className="mx-auto max-w-6xl px-4 py-5 sm:px-6 sm:py-7">
        {globalVoiceStatus && (
          <div className="mb-4 flex flex-wrap items-center justify-between gap-2 rounded-xl border border-indigo-200 bg-indigo-50 px-4 py-2.5 text-sm font-semibold text-indigo-950">
            <span>{globalVoiceStatus}</span>
            <button
              type="button"
              onClick={() => setGlobalVoiceStatus(null)}
              className="text-xs font-bold text-indigo-700 hover:underline"
            >
              మూసివేయి (Dismiss)
            </button>
          </div>
        )}

        {activeTab === 'dashboard' && (
          <PriorityDashboard
            orders={orders}
            onCompleteOrder={handleCompleteOrder}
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

      {/* Global Voice Assistant Action Button */}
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
            {globalListening ? 'వినబడుతోంది...' : 'మాట్లాడండి (Voice)'}
          </span>
        </button>
      </div>

      {/* Mobile Bottom Navigation Bar */}
      <nav
        aria-label="Mobile bottom navigation"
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
