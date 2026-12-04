import React, { useState } from 'react';
import { Check, Copy, FileCode2, X } from 'lucide-react';

import pubspecYaml from '../../flutter_app/pubspec.yaml?raw';
import mainDart from '../../flutter_app/lib/main.dart?raw';
import garmentModelDart from '../../flutter_app/lib/models/garment_item.dart?raw';
import customerModelDart from '../../flutter_app/lib/models/customer_model.dart?raw';
import orderModelDart from '../../flutter_app/lib/models/order_model.dart?raw';
import voiceServiceDart from '../../flutter_app/lib/services/voice_service.dart?raw';
import geminiServiceDart from '../../flutter_app/lib/services/gemini_agent_service.dart?raw';
import supabaseServiceDart from '../../flutter_app/lib/services/supabase_service.dart?raw';
import notificationServiceDart from '../../flutter_app/lib/services/notification_service.dart?raw';
import voiceTextFieldDart from '../../flutter_app/lib/widgets/voice_text_field.dart?raw';
import priorityScreenDart from '../../flutter_app/lib/screens/priority_dashboard_screen.dart?raw';
import supabaseAuthGateDart from '../../flutter_app/lib/screens/supabase_auth_gate.dart?raw';
import tailorHomeShellDart from '../../flutter_app/lib/screens/tailor_home_shell.dart?raw';
import orderFormScreenDart from '../../flutter_app/lib/screens/order_form_screen.dart?raw';
import customerEditScreenDart from '../../flutter_app/lib/screens/customer_edit_screen.dart?raw';
import incomeScreenDart from '../../flutter_app/lib/screens/income_dashboard_screen.dart?raw';
import seedDataDart from '../../flutter_app/lib/data/seed_data.dart?raw';

const FLUTTER_FILES = [
  { path: 'pubspec.yaml', content: pubspecYaml },
  { path: 'lib/main.dart', content: mainDart },
  { path: 'lib/models/customer_model.dart', content: customerModelDart },
  { path: 'lib/models/garment_item.dart', content: garmentModelDart },
  { path: 'lib/models/order_model.dart', content: orderModelDart },
  { path: 'lib/services/voice_service.dart', content: voiceServiceDart },
  { path: 'lib/services/gemini_agent_service.dart', content: geminiServiceDart },
  { path: 'lib/services/supabase_service.dart', content: supabaseServiceDart },
  { path: 'lib/services/notification_service.dart', content: notificationServiceDart },
  { path: 'lib/widgets/voice_text_field.dart', content: voiceTextFieldDart },
  { path: 'lib/screens/priority_dashboard_screen.dart', content: priorityScreenDart },
  { path: 'lib/screens/supabase_auth_gate.dart', content: supabaseAuthGateDart },
  { path: 'lib/screens/tailor_home_shell.dart', content: tailorHomeShellDart },
  { path: 'lib/screens/order_form_screen.dart', content: orderFormScreenDart },
  { path: 'lib/screens/customer_edit_screen.dart', content: customerEditScreenDart },
  { path: 'lib/screens/income_dashboard_screen.dart', content: incomeScreenDart },
  { path: 'lib/data/seed_data.dart', content: seedDataDart },
];

interface FlutterCodeModalProps {
  open: boolean;
  onClose: () => void;
}

export const FlutterCodeModal: React.FC<FlutterCodeModalProps> = ({
  open,
  onClose,
}) => {
  const [selectedPath, setSelectedPath] = useState(FLUTTER_FILES[0].path);
  const [copied, setCopied] = useState(false);

  if (!open) return null;

  const activeFile =
    FLUTTER_FILES.find((f) => f.path === selectedPath) || FLUTTER_FILES[0];

  const handleCopy = () => {
    navigator.clipboard?.writeText(activeFile.content);
    setCopied(true);
    setTimeout(() => setCopied(false), 1800);
  };

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 p-2 sm:p-6"
      onClick={onClose}
    >
      <div
        className="flex h-[88vh] w-full max-w-6xl flex-col overflow-hidden rounded-2xl bg-white shadow-2xl"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="flex items-center justify-between border-b border-slate-200 px-5 py-3.5">
          <div className="flex items-center gap-2.5">
            <FileCode2 className="h-5 w-5 text-[#1E3A8A]" />
            <div>
              <h2 className="text-base font-bold text-[#141824]">
                Flutter Mobile Source Code (Material 3 · Dart)
              </h2>
              <p className="text-xs text-slate-500">
                17 project files located in /flutter_app/
              </p>
            </div>
          </div>

          <button
            type="button"
            onClick={onClose}
            className="flex h-10 w-10 items-center justify-center rounded-lg hover:bg-slate-100"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        <div className="flex min-h-0 flex-1 flex-col md:flex-row">
          <aside className="max-h-44 overflow-y-auto border-b border-slate-200 bg-slate-50 p-2 md:max-h-none md:w-72 md:border-b-0 md:border-r">
            {FLUTTER_FILES.map((file) => {
              const active = file.path === activeFile.path;
              return (
                <button
                  key={file.path}
                  type="button"
                  onClick={() => {
                    setSelectedPath(file.path);
                    setCopied(false);
                  }}
                  className={`block w-full rounded-lg px-3 py-2 text-left font-mono text-xs transition-colors ${
                    active
                      ? 'bg-[#1E3A8A] font-semibold text-white'
                      : 'text-slate-700 hover:bg-slate-200/70'
                  }`}
                >
                  {file.path}
                </button>
              );
            })}
          </aside>

          <div className="flex min-h-0 flex-1 flex-col bg-[#0F172A]">
            <div className="flex items-center justify-between border-b border-slate-800 px-4 py-2.5">
              <span className="font-mono text-xs text-slate-300">
                flutter_app/{activeFile.path}
              </span>
              <button
                type="button"
                onClick={handleCopy}
                className="flex items-center gap-1.5 rounded-lg bg-slate-800 px-3 py-1.5 text-xs font-semibold text-white hover:bg-slate-700"
              >
                {copied ? (
                  <>
                    <Check className="h-3.5 w-3.5 text-emerald-400" />
                    <span>Copied</span>
                  </>
                ) : (
                  <>
                    <Copy className="h-3.5 w-3.5" />
                    <span>Copy File</span>
                  </>
                )}
              </button>
            </div>
            <pre className="min-h-0 flex-1 overflow-auto p-4 font-mono text-xs leading-relaxed text-slate-100">
              <code>{activeFile.content}</code>
            </pre>
          </div>
        </div>
      </div>
    </div>
  );
};
