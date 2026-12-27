enum AppLanguage { te, en }

String tr(AppLanguage lang, String telugu, String english) =>
    lang == AppLanguage.en ? english : telugu;
