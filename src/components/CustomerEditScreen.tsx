import React, { useState } from 'react';
import { Edit3, Phone, User, X } from 'lucide-react';
import {
  CustomerModel,
  FamilyMemberProfile,
  GarmentItem,
} from '../types/tailor';
import { VoiceTextField } from './VoiceTextField';
import { AppLanguage, tr } from '../i18n/translations';

interface CustomerEditScreenProps {
  customers: CustomerModel[];
  lang: AppLanguage;
  onUpdateCustomer: (updated: CustomerModel) => Promise<void>;
}

function normalizePhoneSearch(raw: string): string {
  let digits = raw.replace(/\D/g, '');
  if (digits.startsWith('0091') && digits.length > 10) {
    digits = digits.slice(4);
  } else if (digits.startsWith('91') && digits.length > 10) {
    digits = digits.slice(2);
  }
  return digits;
}

export const CustomerEditScreen: React.FC<CustomerEditScreenProps> = ({
  customers,
  lang,
  onUpdateCustomer,
}) => {
  const [searchQuery, setSearchQuery] = useState('');
  const [editingTarget, setEditingTarget] = useState<{
    customer: CustomerModel;
    member: FamilyMemberProfile;
    garment: GarmentItem;
  } | null>(null);

  const [editModel, setEditModel] = useState('');
  const [editChest, setEditChest] = useState('');
  const [editWaist, setEditWaist] = useState('');
  const [editLength, setEditLength] = useState('');
  const [editSleeve, setEditSleeve] = useState('');
  const [editHip, setEditHip] = useState('');
  const [editBottomLength, setEditBottomLength] = useState('');
  const [editThigh, setEditThigh] = useState('');
  const [editKnee, setEditKnee] = useState('');
  const [editAnkle, setEditAnkle] = useState('');
  const [editInseam, setEditInseam] = useState('');
  const [editPrice, setEditPrice] = useState('');
  const [editError, setEditError] = useState<string | null>(null);

  // Strictly search customers ONLY by mobile number digits.
  const phoneQuery = normalizePhoneSearch(searchQuery);
  const filtered = customers.filter((c) => {
    if (!searchQuery.trim()) return true;
    if (!phoneQuery) return false;
    return c.phone.includes(phoneQuery);
  });

  const openEditor = (
    customer: CustomerModel,
    member: FamilyMemberProfile,
    garment: GarmentItem
  ) => {
    setEditError(null);
    setEditingTarget({ customer, member, garment });
    setEditModel(garment.garmentTypeAndModel);
    setEditChest(garment.measurements.chest);
    setEditWaist(garment.measurements.waist);
    setEditLength(garment.measurements.length);
    setEditSleeve(garment.measurements.sleeve);
    setEditHip(garment.measurements.hip ?? '');
    setEditBottomLength(garment.measurements.bottomLength ?? '');
    setEditThigh(garment.measurements.thigh ?? '');
    setEditKnee(garment.measurements.knee ?? '');
    setEditAnkle(garment.measurements.ankle ?? '');
    setEditInseam(garment.measurements.inseam ?? '');
    setEditPrice(String(garment.price || ''));
  };

  const handleSaveEdit = async () => {
    if (!editingTarget) return;
    const { customer, member, garment } = editingTarget;
    const updatedGarment: GarmentItem = {
      ...garment,
      garmentTypeAndModel: editModel.trim() || garment.garmentTypeAndModel,
      measurements: {
        chest: editChest.trim(),
        waist: editWaist.trim(),
        length: editLength.trim(),
        sleeve: editSleeve.trim(),
        hip: editHip.trim(),
        bottomLength: editBottomLength.trim(),
        thigh: editThigh.trim(),
        knee: editKnee.trim(),
        ankle: editAnkle.trim(),
        inseam: editInseam.trim(),
      },
      price: Number(editPrice) || garment.price,
    };

    const updatedCustomer: CustomerModel = {
      ...customer,
      updatedAt: new Date().toISOString(),
      familyMembers: customer.familyMembers.map((m) =>
        m.memberId !== member.memberId
          ? m
          : {
              ...m,
              savedGarments: m.savedGarments.map((g) =>
                g.id === garment.id ? updatedGarment : g
              ),
            }
      ),
    };

    try {
      await onUpdateCustomer(updatedCustomer);
      setEditingTarget(null);
    } catch (error) {
      console.error('Unable to save measurements:', error);
      setEditError(
        tr(
          lang,
          'కొలతలను భద్రపరచలేకపోయాము. మళ్లీ ప్రయత్నించండి.',
          'Could not save measurements. Please try again.'
        )
      );
    }
  };

  const hasBottom = (m: GarmentItem['measurements']) =>
    Boolean(m.hip || m.bottomLength || m.thigh || m.knee || m.ankle || m.inseam);

  return (
    <div className="space-y-6">
      <div className="rounded-2xl border border-slate-200 bg-white p-5">
        <VoiceTextField
          value={searchQuery}
          onChange={setSearchQuery}
          onVoiceCompleted={setSearchQuery}
          teluguLabel="మొబైల్ నంబర్‌తో వెతకండి"
          englishLabel="Search by Mobile Number"
          placeholder="9848012345"
          inputMode="tel"
          mono
          lang={lang}
          quickVoiceExamples={['9848012345', '9912345678']}
        />
      </div>

      {filtered.length === 0 ? (
        <div className="rounded-2xl border border-slate-200 bg-white p-10 text-center">
          <p className="font-telugu text-base font-bold text-[#141824]">
            {tr(
              lang,
              'ఈ మొబైల్ నంబర్‌తో కస్టమర్ దొరకలేదు',
              'No customer found for this mobile number'
            )}
          </p>
        </div>
      ) : (
        <div className="space-y-4">
          {filtered.map((customer) => (
            <section
              key={customer.phone}
              className="rounded-2xl border border-slate-200 bg-white p-5 space-y-4"
            >
              <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-100 pb-3">
                <div>
                  <h3 className="font-telugu text-lg font-bold text-[#141824]">
                    {customer.primaryContactName}
                  </h3>
                  <p className="mt-0.5 flex items-center gap-1.5 font-mono-num text-sm font-semibold text-slate-600">
                    <Phone className="h-3.5 w-3.5" />
                    <span>{customer.phone}</span>
                    <span aria-hidden="true">·</span>
                    <span>
                      {customer.familyMembers.length}{' '}
                      {tr(lang, 'కుటుంబ సభ్యులు', 'family members')}
                    </span>
                  </p>
                </div>
              </div>

              <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
                {customer.familyMembers.map((member) => (
                  <div
                    key={member.memberId}
                    className="rounded-xl border border-slate-200 bg-[#F8F7F4] p-4 space-y-3"
                  >
                    <div className="flex items-center gap-2">
                      <User className="h-4 w-4 text-[#1E3A8A]" />
                      <span className="font-telugu text-base font-bold text-[#141824]">
                        {member.name}
                      </span>
                      <span className="text-xs font-medium text-slate-500">
                        · {member.relationLabel}
                      </span>
                    </div>

                    <div className="space-y-2.5">
                      {member.savedGarments.map((g) => (
                        <div
                          key={g.id}
                          className="flex items-start gap-3 rounded-xl border border-slate-200 bg-white p-3"
                        >
                          {g.samplePhotoUrl && (
                            <img
                              src={g.samplePhotoUrl}
                              alt={g.garmentTypeAndModel}
                              referrerPolicy="no-referrer"
                              className="h-14 w-14 shrink-0 rounded-lg object-cover border border-slate-200"
                            />
                          )}
                          <div className="min-w-0 flex-1">
                            <p className="font-telugu text-sm font-bold text-[#141824]">
                              {g.garmentTypeAndModel}
                            </p>
                            <p className="mt-1 font-mono-num text-xs text-slate-600">
                              {tr(lang, 'ఛాతీ', 'Chest')}: {g.measurements.chest || '-'} ·{' '}
                              {tr(lang, 'నడుము', 'Waist')}: {g.measurements.waist || '-'} ·{' '}
                              {tr(lang, 'పొడవు', 'Length')}: {g.measurements.length || '-'} ·{' '}
                              {tr(lang, 'చేతి పొడవు', 'Sleeve')}: {g.measurements.sleeve || '-'}
                            </p>
                            {hasBottom(g.measurements) && (
                              <p className="mt-0.5 font-mono-num text-xs text-teal-800">
                                {tr(lang, 'హిప్', 'Hip')}: {g.measurements.hip || '-'} ·{' '}
                                {tr(lang, 'బాటమ్', 'Bot.Len')}: {g.measurements.bottomLength || '-'} ·{' '}
                                {tr(lang, 'తొడ', 'Thigh')}: {g.measurements.thigh || '-'} ·{' '}
                                {tr(lang, 'మోకాలు', 'Knee')}: {g.measurements.knee || '-'} ·{' '}
                                {tr(lang, 'మోరి', 'Ankle')}: {g.measurements.ankle || '-'} ·{' '}
                                {tr(lang, 'ఇన్‌సీమ్', 'Inseam')}: {g.measurements.inseam || '-'}
                              </p>
                            )}
                            <p className="mt-0.5 font-mono-num text-xs font-bold text-emerald-700">
                              ₹{g.price}
                            </p>
                          </div>
                          <button
                            type="button"
                            onClick={() => openEditor(customer, member, g)}
                            className="flex min-h-[44px] min-w-[44px] shrink-0 items-center justify-center rounded-xl border border-slate-200 bg-slate-50 text-[#1E3A8A] hover:bg-indigo-50"
                            title={tr(lang, 'కొలతలు మార్చండి', 'Edit measurements')}
                          >
                            <Edit3 className="h-4 w-4" />
                          </button>
                        </div>
                      ))}
                    </div>
                  </div>
                ))}
              </div>
            </section>
          ))}
        </div>
      )}

      {/* Edit Modal */}
      {editingTarget && (
        <div
          className="fixed inset-0 z-50 flex items-end sm:items-center justify-center bg-black/60 p-0 sm:p-4"
          onClick={() => setEditingTarget(null)}
        >
          <div
            className="w-full sm:max-w-lg rounded-t-3xl sm:rounded-2xl bg-white p-6 shadow-2xl space-y-4 max-h-[90vh] overflow-y-auto"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between border-b border-slate-200 pb-3">
              <div>
                <h3 className="font-telugu text-lg font-bold text-[#141824]">
                  {tr(lang, 'కొలతలు మార్చండి', 'Edit Measurements')}
                </h3>
                <p className="text-xs text-slate-600">
                  {editingTarget.member.name} ({editingTarget.customer.phone})
                </p>
              </div>
              <button
                type="button"
                onClick={() => setEditingTarget(null)}
                className="flex h-10 w-10 items-center justify-center rounded-lg hover:bg-slate-100"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            <VoiceTextField
              value={editModel}
              onChange={setEditModel}
              teluguLabel="బట్ట రకం & మోడల్"
              englishLabel="Garment & Design"
              lang={lang}
            />

            <p className="text-xs font-bold uppercase tracking-wide text-[#1E3A8A]">
              {tr(lang, 'పై బట్ట కొలతలు', 'Upper Measurements')}
            </p>
            <div className="grid grid-cols-2 gap-3">
              <VoiceTextField value={editChest} onChange={setEditChest} teluguLabel="ఛాతీ" englishLabel="Chest" mono lang={lang} />
              <VoiceTextField value={editWaist} onChange={setEditWaist} teluguLabel="నడుము" englishLabel="Waist" mono lang={lang} />
              <VoiceTextField value={editLength} onChange={setEditLength} teluguLabel="పొడవు" englishLabel="Length" mono lang={lang} />
              <VoiceTextField value={editSleeve} onChange={setEditSleeve} teluguLabel="చేతులు" englishLabel="Sleeve" mono lang={lang} />
            </div>

            <p className="text-xs font-bold uppercase tracking-wide text-teal-800 pt-1">
              {tr(lang, 'బాటమ్ కొలతలు', 'Bottom Measurements')}
            </p>
            <div className="grid grid-cols-2 gap-3">
              <VoiceTextField value={editHip} onChange={setEditHip} teluguLabel="హిప్" englishLabel="Hip" mono lang={lang} />
              <VoiceTextField value={editBottomLength} onChange={setEditBottomLength} teluguLabel="బాటమ్ పొడవు" englishLabel="Bottom Length" mono lang={lang} />
              <VoiceTextField value={editThigh} onChange={setEditThigh} teluguLabel="తొడ" englishLabel="Thigh" mono lang={lang} />
              <VoiceTextField value={editKnee} onChange={setEditKnee} teluguLabel="మోకాలు" englishLabel="Knee" mono lang={lang} />
              <VoiceTextField value={editAnkle} onChange={setEditAnkle} teluguLabel="అంకుల్ / మోరి" englishLabel="Ankle / Opening" mono lang={lang} />
              <VoiceTextField value={editInseam} onChange={setEditInseam} teluguLabel="ఇన్‌సీమ్ / క్రాచ్" englishLabel="Inseam / Crotch" mono lang={lang} />
            </div>

            <VoiceTextField
              value={editPrice}
              onChange={(v) => setEditPrice(v.replace(/[^\d.]/g, ''))}
              teluguLabel="ధర (₹)"
              englishLabel="Price (₹)"
              mono
              lang={lang}
            />

            {editError && (
              <p role="alert" className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-800">
                {editError}
              </p>
            )}

            <div className="flex gap-3 pt-2">
              <button
                type="button"
                onClick={() => setEditingTarget(null)}
                className="min-h-[50px] flex-1 rounded-xl border border-slate-300 bg-white font-bold text-slate-700 hover:bg-slate-50"
              >
                {tr(lang, 'రద్దు', 'Cancel')}
              </button>
              <button
                type="button"
                onClick={handleSaveEdit}
                className="min-h-[50px] flex-1 rounded-xl bg-[#1E3A8A] font-bold text-white hover:bg-[#172D6E]"
              >
                {tr(lang, 'భద్రపరచండి', 'Save')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
