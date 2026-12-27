import React, { useRef, useState } from 'react';
import {
  Camera,
  Plus,
  Trash2,
  UserPlus,
  Users,
} from 'lucide-react';
import { SupabaseClient } from '@supabase/supabase-js';
import {
  CustomerModel,
  GarmentItem,
  GarmentMeasurements,
  OrderCategory,
  OrderModel,
  toLocalDateIso,
} from '../types/tailor';
import { VoiceTextField } from './VoiceTextField';
import { parseRelativeDeadline } from '../services/deadlineParser';
import { uploadSamplePhoto } from '../services/supabaseRepository';
import { speakTelugu } from '../services/voiceService';
import { AppLanguage, tr } from '../i18n/translations';

interface OrderFormScreenProps {
  customers: CustomerModel[];
  client: SupabaseClient;
  ownerId: string;
  lang: AppLanguage;
  onSaveOrder: (order: OrderModel, relationLabel: string) => Promise<void>;
}

const QUICK_ALTERATIONS = [
  { te: 'జిప్ మార్పు', en: 'Zip Change', price: '100' },
  { te: 'బిగింపు', en: 'Tightening', price: '150' },
  { te: 'ఫాల్ మరియు పికో', en: 'Fall & Pico', price: '150' },
  { te: 'పొడవు తగ్గించడం', en: 'Length Hemming', price: '120' },
];

function defaultDeadlineIso(daysOffset = 3): string {
  const d = new Date();
  d.setDate(d.getDate() + daysOffset);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

function createEmptyGarment(index: number): GarmentItem {
  return {
    id: `g_${Date.now()}_${index}`,
    garmentTypeAndModel: '',
    useSampleGarment: false,
    measurements: {
      chest: '',
      waist: '',
      length: '',
      sleeve: '',
      hip: '',
      bottomLength: '',
      thigh: '',
      knee: '',
      ankle: '',
      inseam: '',
    },
    price: 0,
  };
}

function parseGarmentPrice(value: string): number {
  return Number(value.replace(/[^\d.]/g, '')) || 0;
}

export const OrderFormScreen: React.FC<OrderFormScreenProps> = ({
  customers,
  client,
  ownerId,
  lang,
  onSaveOrder,
}) => {
  const [phone, setPhone] = useState('');
  const [selectedMemberId, setSelectedMemberId] = useState<string | null>(null);
  const [isNewPerson, setIsNewPerson] = useState(false);
  const [customerName, setCustomerName] = useState('');
  const [relationLabel, setRelationLabel] = useState('స్వయం');
  const [category, setCategory] = useState<OrderCategory>('new_stitching');

  const [deadlineSpoken, setDeadlineSpoken] = useState(
    lang === 'en' ? '3 days' : '3 రోజుల్లో'
  );
  const [deadlineDate, setDeadlineDate] = useState(defaultDeadlineIso(3));
  const [deadlineStatus, setDeadlineStatus] = useState<string | null>(null);

  const [garments, setGarments] = useState<GarmentItem[]>([
    createEmptyGarment(0),
  ]);
  const [garmentPriceDrafts, setGarmentPriceDrafts] = useState(['']);
  const [photoUploadingIdx, setPhotoUploadingIdx] = useState<number | null>(null);
  const [photoErrors, setPhotoErrors] = useState<Record<number, string>>({});
  const [paidAmount, setPaidAmount] = useState('0');
  const [formError, setFormError] = useState<string | null>(null);
  const [isSavingOrder, setIsSavingOrder] = useState(false);
  const submitInProgressRef = useRef(false);
  const pendingOrderIdRef = useRef<string | null>(null);

  const normalizedPhone = phone.replace(/\D/g, '').slice(-10);
  const matchedCustomer =
    normalizedPhone.length === 10
      ? customers.find((c) => c.phone === normalizedPhone) ?? null
      : null;

  const handlePhoneChange = (val: string) => {
    setPhone(val);
    const digits = val.replace(/\D/g, '').slice(-10);
    if (digits.length === 10) {
      const found = customers.find((c) => c.phone === digits);
      if (found && found.familyMembers.length > 0 && !isNewPerson) {
        const first = found.familyMembers[0];
        setSelectedMemberId(first.memberId);
        setCustomerName(first.name);
        setRelationLabel(first.relationLabel);
      }
    } else {
      setSelectedMemberId(null);
      setIsNewPerson(false);
    }
  };

  const handleSelectFamilyMember = (memberId: string) => {
    if (!matchedCustomer) return;
    const member = matchedCustomer.familyMembers.find(
      (m) => m.memberId === memberId
    );
    if (!member) return;
    setIsNewPerson(false);
    setSelectedMemberId(member.memberId);
    setCustomerName(member.name);
    setRelationLabel(member.relationLabel);
  };

  const handleNewFamilyPerson = () => {
    setIsNewPerson(true);
    setSelectedMemberId(null);
    setCustomerName('');
    setRelationLabel(tr(lang, 'కుటుంబ సభ్యులు', 'Family Member'));
  };

  // Deterministic local deadline parser (no AI dependency on New Order page).
  const applyRelativeDeadline = (spoken: string, speak = false) => {
    setDeadlineSpoken(spoken);
    const localResult = parseRelativeDeadline(spoken);
    if (localResult) {
      setDeadlineDate(localResult.deadlineIso);
      const msg =
        lang === 'en'
          ? `Delivery date set to ${localResult.deadlineIso}.`
          : localResult.teluguConfirmation;
      setDeadlineStatus(msg);
      if (speak) {
        void speakTelugu(msg, lang);
      }
    } else if (speak && spoken.trim()) {
      setDeadlineStatus(
        tr(
          lang,
          'తేదీని గుర్తించలేకపోయాము. "రేపు" లేదా "3 రోజుల్లో" అని రాయండి, లేదా క్యాలెండర్‌లో ఎంచుకోండి.',
          'Could not parse date. Type e.g. "tomorrow" or "3 days", or pick from the calendar.'
        )
      );
    }
  };

  const updateGarment = (index: number, patch: Partial<GarmentItem>) => {
    setGarments((prev) =>
      prev.map((item, i) => (i === index ? { ...item, ...patch } : item))
    );
  };

  const updateMeasurement = (
    index: number,
    key: keyof GarmentMeasurements,
    value: string
  ) => {
    setGarments((prev) =>
      prev.map((item, i) =>
        i === index
          ? {
              ...item,
              measurements: { ...item.measurements, [key]: value },
            }
          : item
      )
    );
  };

  const handlePhotoFile = async (
    index: number,
    event: React.ChangeEvent<HTMLInputElement>
  ) => {
    const file = event.target.files?.[0];
    if (!file) return;

    const orderId = pendingOrderIdRef.current ?? `ord_${Date.now()}`;
    pendingOrderIdRef.current = orderId;

    setPhotoUploadingIdx(index);
    setPhotoErrors((prev) => {
      const next = { ...prev };
      delete next[index];
      return next;
    });

    try {
      const publicUrl = await uploadSamplePhoto(client, ownerId, orderId, file);
      updateGarment(index, {
        useSampleGarment: true,
        samplePhotoUrl: publicUrl,
      });
    } catch (err) {
      console.error('Photo upload failed:', err);
      const raw = err instanceof Error ? err.message : String(err);
      const msg = raw.toLowerCase().includes('bucket')
        ? tr(
            lang,
            'Supabase లో "sample-photos" స్టోరేజ్ బకెట్ లేదు. దయచేసి Storage SQL ను అమలు చేయండి.',
            'Supabase Storage bucket "sample-photos" is missing. Please run the Storage SQL migration.'
          )
        : tr(
            lang,
            `ఫోటోను అప్‌లోడ్ చేయలేకపోయాము: ${raw}`,
            `Could not upload photo: ${raw}`
          );
      setPhotoErrors((prev) => ({ ...prev, [index]: msg }));
    } finally {
      setPhotoUploadingIdx(null);
      event.target.value = '';
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (submitInProgressRef.current) return;
    setFormError(null);

    if (normalizedPhone.length !== 10) {
      setFormError(
        tr(
          lang,
          'దయచేసి సరైన పది అంకెల ఫోన్ నంబర్ నమోదు చేయండి.',
          'Please enter a valid 10-digit mobile number.'
        )
      );
      return;
    }
    if (!customerName.trim()) {
      setFormError(
        tr(
          lang,
          'దయచేసి కస్టమర్ పేరు నమోదు చేయండి.',
          'Please enter the customer name.'
        )
      );
      return;
    }
    if (garments.some((garment) => !garment.garmentTypeAndModel.trim())) {
      setFormError(
        tr(
          lang,
          'ప్రతి బట్టకు రకం లేదా పేరు నమోదు చేయండి.',
          'Please enter a type or name for every garment.'
        )
      );
      return;
    }

    submitInProgressRef.current = true;
    setIsSavingOrder(true);

    const sanitizedGarments = garments.map((g, idx) => ({
      ...g,
      garmentTypeAndModel:
        g.garmentTypeAndModel.trim() || `${idx + 1}. బట్ట`,
      price: parseGarmentPrice(garmentPriceDrafts[idx] ?? String(g.price)),
    }));

    const newOrder: OrderModel = {
      id: pendingOrderIdRef.current ?? `ord_${Date.now()}`,
      phone: normalizedPhone,
      familyMemberId: selectedMemberId || `fam_${Date.now()}`,
      customerName: customerName.trim(),
      category,
      garments: sanitizedGarments,
      createdAt: toLocalDateIso(),
      deadlineDate,
      status: 'pending',
      paidAmount: Number(paidAmount) || 0,
    };
    pendingOrderIdRef.current = newOrder.id;

    try {
      await onSaveOrder(newOrder, relationLabel);
      pendingOrderIdRef.current = null;
      await speakTelugu(
        lang === 'en'
          ? `Order saved for ${customerName}.`
          : `${customerName} గారి ఆర్డర్ సేవ్ చేయబడింది.`,
        lang
      );
    } catch (err) {
      console.error('Unable to save order:', err);
      setFormError(
        tr(
          lang,
          'ఆర్డర్‌ను భద్రపరచలేకపోయాము. మళ్లీ ప్రయత్నించండి.',
          'Could not save order. Please try again.'
        )
      );
    } finally {
      submitInProgressRef.current = false;
      setIsSavingOrder(false);
    }
  };

  const totalOrderPrice = garmentPriceDrafts.reduce(
    (sum, price) => sum + parseGarmentPrice(price),
    0
  );

  return (
    <form onSubmit={handleSubmit} className="space-y-6">
      {/* Section 1: Customer Details */}
      <section className="rounded-2xl border border-slate-200 bg-white p-5 space-y-4">
        <div className="flex items-center justify-between gap-2">
          <h2 className="font-telugu text-lg font-bold text-[#141824]">
            {tr(lang, '1. కస్టమర్ వివరాలు', '1. Customer Details')}
          </h2>
          {matchedCustomer && (
            <span className="text-xs font-bold text-emerald-700">
              {matchedCustomer.familyMembers.length}{' '}
              {tr(lang, 'కుటుంబ సభ్యులు', 'family members')}
            </span>
          )}
        </div>

        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          <VoiceTextField
            value={phone}
            onChange={handlePhoneChange}
            onVoiceCompleted={handlePhoneChange}
            teluguLabel="మొబైల్ నంబర్"
            englishLabel="Mobile Number (10 digits)"
            placeholder="9848012345"
            inputMode="tel"
            mono
            lang={lang}
            quickVoiceExamples={['9848012345', '9912345678']}
          />

          <VoiceTextField
            value={customerName}
            onChange={setCustomerName}
            teluguLabel="కస్టమర్ పేరు"
            englishLabel="Customer Name"
            placeholder={tr(lang, 'ఉదా: లక్ష్మి', 'e.g. Lakshmi')}
            lang={lang}
          />
        </div>

        {matchedCustomer && (
          <div className="rounded-xl border border-indigo-200 bg-indigo-50/60 p-3.5">
            <div className="flex items-center gap-2 text-xs font-bold text-indigo-900">
              <Users className="h-4 w-4" />
              <span>
                {tr(
                  lang,
                  `ఈ నంబర్‌పై ఉన్న కుటుంబ సభ్యులు · ${matchedCustomer.phone}`,
                  `Family members on ${matchedCustomer.phone}`
                )}
              </span>
            </div>
            <div className="mt-2.5 flex flex-wrap gap-2">
              {matchedCustomer.familyMembers.map((member) => {
                const active = selectedMemberId === member.memberId && !isNewPerson;
                return (
                  <button
                    key={member.memberId}
                    type="button"
                    onClick={() => handleSelectFamilyMember(member.memberId)}
                    className={`min-h-[44px] rounded-xl border px-3.5 py-2 text-sm font-semibold transition-colors ${
                      active
                        ? 'border-[#1E3A8A] bg-[#1E3A8A] text-white'
                        : 'border-indigo-200 bg-white text-[#141824] hover:bg-indigo-100/50'
                    }`}
                  >
                    {member.name} · {member.relationLabel}
                  </button>
                );
              })}

              <button
                type="button"
                onClick={handleNewFamilyPerson}
                className={`flex min-h-[44px] items-center gap-1.5 rounded-xl border px-3.5 py-2 text-sm font-semibold transition-colors ${
                  isNewPerson
                    ? 'border-[#059669] bg-[#059669] text-white'
                    : 'border-dashed border-indigo-400 bg-white text-indigo-900 hover:bg-indigo-50'
                }`}
              >
                <UserPlus className="h-4 w-4" />
                <span>{tr(lang, 'కొత్త వ్యక్తి', 'New Person')}</span>
              </button>
            </div>
          </div>
        )}

        {/* Order Category Toggle */}
        <div className="space-y-2 pt-1">
          <span className="block font-telugu text-sm font-bold text-[#141824]">
            {tr(lang, 'పని రకం', 'Order Type')}
          </span>
          <div className="grid grid-cols-2 gap-3">
            <button
              type="button"
              onClick={() => setCategory('new_stitching')}
              className={`min-h-[54px] rounded-xl border px-4 py-3 text-base font-bold transition-colors ${
                category === 'new_stitching'
                  ? 'border-[#1E3A8A] bg-[#1E3A8A] text-white'
                  : 'border-slate-300 bg-slate-50 text-[#141824] hover:bg-slate-100'
              }`}
            >
              {tr(lang, 'కొత్త కుట్టు', 'New Stitching')}
            </button>
            <button
              type="button"
              onClick={() => setCategory('alteration')}
              className={`min-h-[54px] rounded-xl border px-4 py-3 text-base font-bold transition-colors ${
                category === 'alteration'
                  ? 'border-[#D97706] bg-[#D97706] text-white'
                  : 'border-slate-300 bg-slate-50 text-[#141824] hover:bg-slate-100'
              }`}
            >
              {tr(lang, 'మార్పులు', 'Alteration')}
            </button>
          </div>

          {category === 'alteration' && (
            <div className="flex flex-wrap gap-2 pt-1">
              {QUICK_ALTERATIONS.map((alt) => {
                const label = lang === 'en' ? alt.en : alt.te;
                return (
                  <button
                    key={alt.en}
                    type="button"
                    onClick={() => {
                      updateGarment(0, {
                        garmentTypeAndModel: label,
                        alterationType: label,
                        price: Number(alt.price),
                      });
                      setGarmentPriceDrafts((previous) =>
                        previous.map((price, index) =>
                          index === 0 ? alt.price : price
                        )
                      );
                    }}
                    className="min-h-[40px] rounded-xl border border-amber-300 bg-amber-50 px-3 py-1.5 text-xs font-bold text-amber-950 hover:bg-amber-100"
                  >
                    + {label} (₹{alt.price})
                  </button>
                );
              })}
            </div>
          )}
        </div>

        {/* Local Deterministic Deadline Parser + Calendar (NO AI!) */}
        <div className="grid grid-cols-1 gap-4 pt-1 md:grid-cols-2">
          <div>
            <VoiceTextField
              value={deadlineSpoken}
              onChange={(val) => applyRelativeDeadline(val, false)}
              onVoiceCompleted={(val) => applyRelativeDeadline(val, true)}
              teluguLabel="ఇవ్వాల్సిన తేదీ (ఉదా: 3 రోజుల్లో)"
              englishLabel="Delivery In (e.g. 3 days)"
              placeholder={tr(lang, 'ఉదా: "3 రోజుల్లో", "రేపు"', 'e.g. "tomorrow", "3 days"')}
              lang={lang}
              quickVoiceExamples={
                lang === 'en'
                  ? ['tomorrow', '3 days', 'next week']
                  : ['రేపు', '3 రోజుల్లో', 'వచ్చే వారం']
              }
            />
            {deadlineStatus && (
              <p className="mt-2 text-xs font-semibold text-emerald-800">
                {deadlineStatus}
              </p>
            )}
          </div>

          <div className="space-y-1.5">
            <label className="block font-telugu text-[15px] font-bold text-[#141824]">
              {tr(lang, 'ఖచ్చితమైన గడువు తేదీ', 'Exact Delivery Date')}
            </label>
            <input
              type="date"
              value={deadlineDate}
              onChange={(e) => setDeadlineDate(e.target.value)}
              className="font-mono-num min-h-[52px] w-full rounded-xl border border-slate-300 bg-white px-3.5 py-2.5 text-base font-semibold text-[#141824] focus:border-indigo-700 focus:outline-none"
            />
          </div>
        </div>
      </section>

      {/* Section 2: Multi-Garment Builder (Upper + Bottom Measurements) */}
      <section className="space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="font-telugu text-lg font-bold text-[#141824]">
              {tr(lang, '2. బట్టల వివరాలు', '2. Garment Details')}
            </h2>
            <p className="text-xs text-slate-600">
              {tr(
                lang,
                'పై మరియు బాటమ్ బట్టల కొలతలను విడిగా నమోదు చేయండి.',
                'Enter upper and bottom garment measurements separately.'
              )}
            </p>
          </div>
          <p
            aria-live="polite"
            aria-atomic="true"
            className="rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2 font-mono-num text-sm font-bold text-emerald-800"
          >
            {tr(lang, 'మొత్తం ధర', 'Total')}: ₹{totalOrderPrice}
          </p>
        </div>

        <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
          {garments.map((g, idx) => (
            <div
              key={g.id}
              className="rounded-2xl border border-slate-300 bg-white p-5 space-y-4"
            >
              <div className="flex items-center justify-between">
                <h3 className="font-telugu text-base font-bold text-[#141824]">
                  {tr(lang, `బట్ట సంఖ్య ${idx + 1}`, `Garment #${idx + 1}`)}
                </h3>
                {garments.length > 1 && (
                  <button
                    type="button"
                    onClick={() => {
                      setGarments((prev) => prev.filter((_, i) => i !== idx));
                      setGarmentPriceDrafts((prev) =>
                        prev.filter((_, i) => i !== idx)
                      );
                    }}
                    className="flex h-10 w-10 items-center justify-center rounded-lg text-red-600 hover:bg-red-50"
                    title={tr(lang, 'తొలగించు', 'Remove')}
                  >
                    <Trash2 className="h-5 w-5" />
                  </button>
                )}
              </div>

              <VoiceTextField
                value={g.garmentTypeAndModel}
                onChange={(val) =>
                  updateGarment(idx, { garmentTypeAndModel: val })
                }
                teluguLabel="బట్ట రకం & మోడల్"
                englishLabel="Garment Type & Model"
                placeholder={tr(
                  lang,
                  `${idx + 1}. బ్లౌజ్ / డ్రెస్ / ప్యాంట్`,
                  `${idx + 1}. Blouse / Dress / Pant`
                )}
                lang={lang}
              />

              {/* Mode Switch */}
              <div className="grid grid-cols-2 gap-2 rounded-xl bg-slate-100 p-1">
                <button
                  type="button"
                  onClick={() =>
                    updateGarment(idx, { useSampleGarment: false })
                  }
                  className={`min-h-[42px] rounded-lg px-3 py-1.5 text-xs font-bold transition-colors ${
                    !g.useSampleGarment
                      ? 'bg-white text-[#141824] shadow-sm'
                      : 'text-slate-600 hover:text-[#141824]'
                  }`}
                >
                  {tr(lang, 'కొలతలు', 'Measurements')}
                </button>
                <button
                  type="button"
                  onClick={() => updateGarment(idx, { useSampleGarment: true })}
                  className={`min-h-[42px] rounded-lg px-3 py-1.5 text-xs font-bold transition-colors ${
                    g.useSampleGarment
                      ? 'bg-white text-[#1E3A8A] shadow-sm'
                      : 'text-slate-600 hover:text-[#141824]'
                  }`}
                >
                  {tr(lang, 'పాత బట్ట ఇచ్చారు', 'Sample Garment')}
                </button>
              </div>

              {g.useSampleGarment ? (
                <div className="space-y-3 rounded-xl border border-dashed border-indigo-300 bg-indigo-50/40 p-4">
                  <label className="flex min-h-[52px] cursor-pointer items-center justify-center gap-2 rounded-xl bg-[#1E3A8A] px-4 py-3 text-sm font-bold text-white hover:bg-[#172D6E]">
                    <Camera className="h-5 w-5" />
                    <span>
                      {photoUploadingIdx === idx
                        ? tr(lang, 'అప్‌లోడ్ అవుతోంది...', 'Uploading...')
                        : tr(lang, 'నమూనా బట్ట ఫోటో తీయండి', 'Upload Sample Photo')}
                    </span>
                    <input
                      type="file"
                      accept="image/*"
                      capture="environment"
                      disabled={photoUploadingIdx === idx}
                      onChange={(e) => handlePhotoFile(idx, e)}
                      className="sr-only"
                    />
                  </label>
                  {photoErrors[idx] && (
                    <p
                      role="alert"
                      className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-xs font-semibold text-red-800"
                    >
                      {photoErrors[idx]}
                    </p>
                  )}
                  {g.samplePhotoUrl && (
                    <img
                      src={g.samplePhotoUrl}
                      alt={tr(lang, 'నమూనా బట్ట', 'Sample garment')}
                      referrerPolicy="no-referrer"
                      className="h-40 w-full rounded-xl object-cover border border-slate-200"
                    />
                  )}
                </div>
              ) : (
                <div className="space-y-4">
                  {/* Upper-body Measurements */}
                  <div className="space-y-2">
                    <p className="text-xs font-bold uppercase tracking-wide text-[#1E3A8A]">
                      {tr(lang, 'పై బట్ట కొలతలు (టాప్ / బ్లౌజ్)', 'Upper Measurements (Top / Blouse)')}
                    </p>
                    <div className="grid grid-cols-2 gap-3">
                      <VoiceTextField
                        value={g.measurements.chest}
                        onChange={(v) => updateMeasurement(idx, 'chest', v)}
                        teluguLabel="ఛాతీ"
                        englishLabel="Chest"
                        placeholder="36"
                        inputMode="decimal"
                        mono
                        lang={lang}
                      />
                      <VoiceTextField
                        value={g.measurements.waist}
                        onChange={(v) => updateMeasurement(idx, 'waist', v)}
                        teluguLabel="నడుము"
                        englishLabel="Waist"
                        placeholder="30"
                        inputMode="decimal"
                        mono
                        lang={lang}
                      />
                      <VoiceTextField
                        value={g.measurements.length}
                        onChange={(v) => updateMeasurement(idx, 'length', v)}
                        teluguLabel="పొడవు"
                        englishLabel="Length"
                        placeholder="14.5"
                        inputMode="decimal"
                        mono
                        lang={lang}
                      />
                      <VoiceTextField
                        value={g.measurements.sleeve}
                        onChange={(v) => updateMeasurement(idx, 'sleeve', v)}
                        teluguLabel="చేతి పొడవు"
                        englishLabel="Sleeve"
                        placeholder="10"
                        inputMode="decimal"
                        mono
                        lang={lang}
                      />
                    </div>
                  </div>

                  {/* Bottom-wear Measurements */}
                  <div className="space-y-2 border-t border-slate-200 pt-3">
                    <p className="text-xs font-bold uppercase tracking-wide text-teal-800">
                      {tr(
                        lang,
                        'బాటమ్ కొలతలు (ప్యాంట్ / సల్వార్ / లెహెంగా)',
                        'Bottom Measurements (Pant / Salwar / Lehenga)'
                      )}
                    </p>
                    <div className="grid grid-cols-2 gap-3">
                      <VoiceTextField
                        value={g.measurements.hip ?? ''}
                        onChange={(v) => updateMeasurement(idx, 'hip', v)}
                        teluguLabel="హిప్"
                        englishLabel="Hip"
                        placeholder="38"
                        inputMode="decimal"
                        mono
                        lang={lang}
                      />
                      <VoiceTextField
                        value={g.measurements.bottomLength ?? ''}
                        onChange={(v) =>
                          updateMeasurement(idx, 'bottomLength', v)
                        }
                        teluguLabel="బాటమ్ పొడవు"
                        englishLabel="Bottom Length"
                        placeholder="39"
                        inputMode="decimal"
                        mono
                        lang={lang}
                      />
                      <VoiceTextField
                        value={g.measurements.thigh ?? ''}
                        onChange={(v) => updateMeasurement(idx, 'thigh', v)}
                        teluguLabel="తొడ"
                        englishLabel="Thigh"
                        placeholder="22"
                        inputMode="decimal"
                        mono
                        lang={lang}
                      />
                      <VoiceTextField
                        value={g.measurements.knee ?? ''}
                        onChange={(v) => updateMeasurement(idx, 'knee', v)}
                        teluguLabel="మోకాలు"
                        englishLabel="Knee"
                        placeholder="15"
                        inputMode="decimal"
                        mono
                        lang={lang}
                      />
                      <VoiceTextField
                        value={g.measurements.ankle ?? ''}
                        onChange={(v) => updateMeasurement(idx, 'ankle', v)}
                        teluguLabel="అంకుల్ / మోరి"
                        englishLabel="Ankle / Opening"
                        placeholder="12"
                        inputMode="decimal"
                        mono
                        lang={lang}
                      />
                      <VoiceTextField
                        value={g.measurements.inseam ?? ''}
                        onChange={(v) => updateMeasurement(idx, 'inseam', v)}
                        teluguLabel="ఇన్‌సీమ్ / క్రాచ్"
                        englishLabel="Inseam / Crotch"
                        placeholder="28"
                        inputMode="decimal"
                        mono
                        lang={lang}
                      />
                    </div>
                  </div>
                </div>
              )}

              <VoiceTextField
                value={garmentPriceDrafts[idx] ?? ''}
                onChange={(value) => {
                  const price = value.replace(/[^\d.]/g, '');
                  setGarmentPriceDrafts((previous) =>
                    previous.map((draft, index) =>
                      index === idx ? price : draft
                    )
                  );
                  updateGarment(idx, { price: parseGarmentPrice(price) });
                }}
                teluguLabel="కుట్టు ధర (₹)"
                englishLabel="Stitching Price (₹)"
                placeholder="650"
                inputMode="numeric"
                mono
                lang={lang}
              />
            </div>
          ))}
        </div>

        <button
          type="button"
          onClick={() => {
            setGarments((prev) => [...prev, createEmptyGarment(prev.length)]);
            setGarmentPriceDrafts((prev) => [...prev, '']);
          }}
          className="flex min-h-[52px] w-full items-center justify-center gap-2 rounded-xl border-2 border-dashed border-slate-300 bg-white px-4 py-3 text-sm font-bold text-[#141824] hover:border-slate-400 hover:bg-slate-50"
        >
          <Plus className="h-5 w-5" />
          <span>{tr(lang, 'మరో బట్ట జోడించు', 'Add Another Garment')}</span>
        </button>
      </section>

      {/* Section 3: Payment Summary & Save */}
      <section className="rounded-2xl border border-slate-200 bg-white p-5 space-y-4">
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 sm:items-end">
          <VoiceTextField
            value={paidAmount}
            onChange={(v) => setPaidAmount(v.replace(/[^\d.]/g, ''))}
            teluguLabel="ముందస్తు చెల్లింపు (₹)"
            englishLabel="Advance Paid (₹)"
            placeholder="0"
            inputMode="numeric"
            mono
            lang={lang}
          />

          <div className="rounded-xl bg-slate-50 border border-slate-200 p-3.5 flex items-center justify-between">
            <div>
              <p className="text-xs font-semibold text-slate-600">
                {tr(
                  lang,
                  `మొత్తం బిల్లు · ${garments.length} బట్టలు`,
                  `Total Bill · ${garments.length} items`
                )}
              </p>
              <p className="font-mono-num text-2xl font-bold text-[#141824]">
                ₹{totalOrderPrice}
              </p>
            </div>
            <div className="text-right">
              <p className="text-xs font-semibold text-slate-600">
                {tr(lang, 'బాకీ', 'Balance')}
              </p>
              <p className="font-mono-num text-lg font-bold text-amber-700">
                ₹{Math.max(0, totalOrderPrice - (Number(paidAmount) || 0))}
              </p>
            </div>
          </div>
        </div>

        {formError && (
          <div className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm font-semibold text-red-800">
            {formError}
          </div>
        )}

        <button
          type="submit"
          disabled={isSavingOrder}
          className="flex min-h-[56px] w-full items-center justify-center gap-2 rounded-xl bg-[#141824] px-6 py-3.5 text-base font-bold text-white hover:bg-slate-800 active:scale-[0.99] transition-all"
        >
          <span>
            {isSavingOrder
              ? tr(lang, 'భద్రపరుస్తున్నాము...', 'Saving...')
              : tr(lang, 'ఆర్డర్ భద్రపరచండి', 'Save Order')}
          </span>
        </button>
      </section>
    </form>
  );
};
