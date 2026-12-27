import React, { useEffect, useState } from 'react';
import {
  IndianRupee,
  LayoutDashboard,
  LogOut,
  PlusCircle,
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
import { SupabaseAuthScreen } from './components/SupabaseAuthScreen';
import { supabaseClient } from './services/supabaseClient';
import {
  loadTailorData,
  saveCustomer,
  saveOrder,
  saveOrderAndCustomer,
} from './services/supabaseRepository';
import {
  AppLanguage,
  getSavedLanguage,
  saveLanguage,
  tr,
} from './i18n/translations';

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
  const [lang, setLang] = useState<AppLanguage>(() => getSavedLanguage());
  const [orders, setOrders] = useState<OrderModel[]>([]);
  const [customers, setCustomers] = useState<CustomerModel[]>([]);
  const [dataLoading, setDataLoading] = useState(true);
  const [dataError, setDataError] = useState<string | null>(null);
  const [reloadToken, setReloadToken] = useState(0);

  const [appStatus, setAppStatus] = useState<string | null>(null);

  const toggleLanguage = () => {
    const next: AppLanguage = lang === 'te' ? 'en' : 'te';
    setLang(next);
    saveLanguage(next);
  };

  const handleSignOut = async () => {
    const { error } = await client.auth.signOut();
    if (error) {
      console.error('Unable to sign out:', error);
      setAppStatus('ఖాతా నుంచి నిష్క్రమించలేకపోయాము.');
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

  const navItems: Array<{
    id: TabId;
    label: string;
    icon: React.ReactNode;
  }> = [
    {
      id: 'dashboard',
      label: tr(lang, 'ప్రాధాన్యత', 'Priority'),
      icon: <LayoutDashboard className="h-5 w-5" />,
    },
    {
      id: 'new_order',
      label: tr(lang, 'కొత్త ఆర్డర్', 'New Order'),
      icon: <PlusCircle className="h-5 w-5" />,
    },
    {
      id: 'customers',
      label: tr(lang, 'కస్టమర్లు', 'Customers'),
      icon: <Users className="h-5 w-5" />,
    },
    {
      id: 'income',
      label: tr(lang, 'ఆదాయం', 'Income'),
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
            {tr(lang, 'టైలర్ అసిస్టెంట్', 'Tailor Assistant')}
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
                  {item.label}
                </button>
              );
            })}
          </nav>

          <div className="flex items-center gap-1.5 shrink-0">
            <button
              type="button"
              onClick={toggleLanguage}
              aria-label={tr(lang, 'Switch to English', 'తెలుగుకు మార్చండి')}
              className="min-h-[38px] rounded-lg border border-slate-300 bg-slate-50 px-2.5 py-1 text-xs font-bold text-[#1E3A8A] hover:bg-indigo-50"
            >
              {lang === 'te' ? 'EN' : 'తెలుగు'}
            </button>
            <button
              type="button"
              onClick={handleSignOut}
              className="flex min-h-[40px] items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-xs font-bold text-slate-600 hover:bg-slate-100"
            >
              <LogOut className="h-4 w-4" />
              <span className="hidden sm:inline">{tr(lang, 'నిష్క్రమించండి', 'Sign out')}</span>
            </button>
          </div>
        </div>
      </header>

      {/* ప్రధాన భాగం */}
      <main className="mx-auto max-w-6xl px-4 py-5 sm:px-6 sm:py-7">
        {appStatus && (
          <div className="mb-4 flex flex-wrap items-center justify-between gap-2 rounded-xl border border-indigo-200 bg-indigo-50 px-4 py-2.5 text-sm font-semibold text-indigo-950">
            <span>{appStatus}</span>
            <button
              type="button"
              onClick={() => setAppStatus(null)}
              className="text-xs font-bold text-indigo-700 hover:underline"
            >
              మూసివేయి
            </button>
          </div>
        )}

        {activeTab === 'dashboard' && (
          <PriorityDashboard
            orders={orders}
            lang={lang}
            onCompleteOrder={handleCompleteOrder}
            onPickupOrder={handlePickupOrder}
          />
        )}

        {activeTab === 'new_order' && (
          <OrderFormScreen
            customers={customers}
            client={client}
            ownerId={userId}
            lang={lang}
            onSaveOrder={handleSaveOrder}
          />
        )}

        {activeTab === 'customers' && (
          <CustomerEditScreen
            customers={customers}
            lang={lang}
            onUpdateCustomer={handleUpdateCustomer}
          />
        )}

        {activeTab === 'income' && (
          <IncomeDashboard
            orders={orders}
            lang={lang}
          />
        )}
      </main>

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
                {item.label}
              </span>
            </button>
          );
        })}
      </nav>

    </div>
  );
}
