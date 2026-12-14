import React, { useState } from 'react';
import { Edit3, Phone, User, X } from 'lucide-react';
import {
  CustomerModel,
  FamilyMemberProfile,
  GarmentItem,
} from '../types/tailor';
import { VoiceTextField } from './VoiceTextField';

interface CustomerEditScreenProps {
  customers: CustomerModel[];
  onUpdateCustomer: (updated: CustomerModel) => Promise<void>;
}

export const CustomerEditScreen: React.FC<CustomerEditScreenProps> = ({
  customers,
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
  const [editPrice, setEditPrice] = useState('');
  const [editError, setEditError] = useState<string | null>(null);

  const filtered = customers.filter((c) => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return true;
    let phoneQuery = q.replace(/\D/g, '');
    if (phoneQuery.startsWith('0091') && phoneQuery.length === 14) {
      phoneQuery = phoneQuery.slice(4);
    } else if (phoneQuery.startsWith('91') && phoneQuery.length === 12) {
      phoneQuery = phoneQuery.slice(2);
    }
    return (
      (phoneQuery.length > 0 && c.phone.includes(phoneQuery)) ||
      c.primaryContactName.toLowerCase().includes(q) ||
      c.familyMembers.some((m) => m.name.toLowerCase().includes(q))
    );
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
      setEditError('కొలతలను భద్రపరచలేకపోయాము. మళ్లీ ప్రయత్నించండి.');
    }
  };

  return (
    <div className="space-y-6">
      <div className="rounded-2xl border border-slate-200 bg-white p-5">
        <VoiceTextField
          value={searchQuery}
          onChange={setSearchQuery}
          onVoiceCompleted={setSearchQuery}
          teluguLabel="కస్టమర్ పేరు లేదా ఫోన్ చెప్పండి"
          englishLabel="Search Customers by Voice or Text"
          placeholder="ఉదా: లక్ష్మి లేదా 98480..."
          quickVoiceExamples={['లక్ష్మి', '9848012345', 'సుబ్బారావు']}
        />
      </div>

      {filtered.length === 0 ? (
        <div className="rounded-2xl border border-slate-200 bg-white p-10 text-center">
          <p className="font-telugu text-base font-bold text-[#141824]">
            కస్టమర్ వివరాలు దొరకలేదు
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
                    <span>{customer.familyMembers.length} కుటుంబ సభ్యులు</span>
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
                              ఛాతీ: {g.measurements.chest || '-'} · నడుము:{' '}
                              {g.measurements.waist || '-'} · పొడవు:{' '}
                              {g.measurements.length || '-'} · చేతి పొడవు:{' '}
                              {g.measurements.sleeve || '-'}
                            </p>
                            <p className="mt-0.5 font-mono-num text-xs font-bold text-emerald-700">
                              ₹{g.price}
                            </p>
                          </div>
                          <button
                            type="button"
                            onClick={() => openEditor(customer, member, g)}
                            className="flex min-h-[44px] min-w-[44px] shrink-0 items-center justify-center rounded-xl border border-slate-200 bg-slate-50 text-[#1E3A8A] hover:bg-indigo-50"
                            title="కొలతలు మార్చండి"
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

      {/* Voice Edit Modal */}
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
                  కొలతలు మార్చండి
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
            />

            <div className="grid grid-cols-2 gap-3">
              <VoiceTextField
                value={editChest}
                onChange={setEditChest}
                teluguLabel="ఛాతీ"
                englishLabel="Chest"
                mono
              />
              <VoiceTextField
                value={editWaist}
                onChange={setEditWaist}
                teluguLabel="నడుము"
                englishLabel="Waist"
                mono
              />
              <VoiceTextField
                value={editLength}
                onChange={setEditLength}
                teluguLabel="పొడవు"
                englishLabel="Length"
                mono
              />
              <VoiceTextField
                value={editSleeve}
                onChange={setEditSleeve}
                teluguLabel="చేతులు"
                englishLabel="Sleeve"
                mono
              />
            </div>

            <VoiceTextField
              value={editPrice}
              onChange={(v) => setEditPrice(v.replace(/[^\d.]/g, ''))}
              teluguLabel="ధర (₹)"
              englishLabel="Price"
              mono
            />

            {editError && (
              <p role="alert" className="rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-800">
                మార్పులను భద్రపరచలేకపోయాము: {editError}
              </p>
            )}

            <div className="flex gap-3 pt-2">
              <button
                type="button"
                onClick={() => setEditingTarget(null)}
                className="min-h-[50px] flex-1 rounded-xl border border-slate-300 bg-white font-bold text-slate-700 hover:bg-slate-50"
              >
                రద్దు
              </button>
              <button
                type="button"
                onClick={handleSaveEdit}
                className="min-h-[50px] flex-1 rounded-xl bg-[#1E3A8A] font-bold text-white hover:bg-[#172D6E]"
              >
                భద్రపరచండి
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
