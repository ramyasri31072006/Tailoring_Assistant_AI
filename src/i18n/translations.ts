export type AppLanguage = 'te' | 'en';

const STORAGE_KEY = 'tailor_app_language';

export function getSavedLanguage(): AppLanguage {
  try {
    const saved = window.localStorage.getItem(STORAGE_KEY);
    return saved === 'en' ? 'en' : 'te';
  } catch {
    return 'te';
  }
}

export function saveLanguage(lang: AppLanguage): void {
  try {
    window.localStorage.setItem(STORAGE_KEY, lang);
  } catch {
    // Ignore storage errors (private mode, etc.)
  }
}

/** Simple bilingual label selector: returns Telugu for 'te' and English for 'en'. */
export function tr(lang: AppLanguage, telugu: string, english: string): string {
  return lang === 'en' ? english : telugu;
}
