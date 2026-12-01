// Central three-language catalog. New interface strings use stable keys.
// Legacy dictionaries are kept as compatibility adapters, not database translations.
export const messages=Object.freeze({
  "log.nav": [
    "Kayıtlar",
    "Logdaten",
    "Activity logs"
  ],
  "log.title": [
    "Kayıtlar · Giriş geçmişi",
    "Logdaten · Anmeldehistorie",
    "Logs · Sign-in history"
  ],
  "log.description": [
    "Belgelenen girişler ve değişiklikler kronolojik sıradadır. Saatler Türkiye saatine göredir. Geçmişte her giriş veya sayfa işlemi kaydedilmemiştir.",
    "Dokumentierte Anmeldungen und Änderungen, chronologisch. Zeiten: Türkiye. Nicht jede Eingabe oder Seitenaktion wurde historisch erfasst.",
    "Recorded sign-ins and changes in chronological order. Times are in Türkiye time. Not every input or page action was historically recorded."
  ],
  "log.people": [
    "Kişiler",
    "Personen",
    "People"
  ],
  "log.registered": [
    "Kayıtlı erişim",
    "Registrierter Zugang",
    "Registered access"
  ],
  "log.feed": [
    "Etkinlik geçmişi",
    "Aktivitätenprotokoll",
    "Activity history"
  ],
  "log.loading": [
    "Kayıtlar yükleniyor…",
    "Lade Einträge …",
    "Loading records…"
  ],
  "log.empty": [
    "Kaydedilmiş etkinlik yok.",
    "Keine protokollierten Aktivitäten vorhanden.",
    "No recorded activity."
  ],
  "log.refresh": [
    "Yenile",
    "Aktualisieren",
    "Refresh"
  ],
  "log.failed": [
    "Kayıtlar yüklenemedi.",
    "Protokoll konnte nicht geladen werden.",
    "Could not load activity logs."
  ],
  "log.actor": [
    "Kullanıcı",
    "Benutzer",
    "User"
  ],
  "log.action": [
    "Uygulama işlemi",
    "App-Aktion",
    "App action"
  ],
  "log.unknown": [
    "Bilinmiyor",
    "Unbekannt",
    "Unknown"
  ],
  "log.last": [
    "Son giriş: ",
    "Letzter Login: ",
    "Last sign-in: "
  ],
  "log.never": [
    "Henüz giriş yok",
    "Noch kein Login",
    "No sign-in yet"
  ],
  "log.open": [
    "Kullanıcı kayıtlarını aç",
    "Benutzerprotokolle öffnen",
    "Open user logs"
  ],
  "log.starts": [
    "Belgelenen oturum başlangıçları: ",
    "Dokumentierte Sitzungsstarts: ",
    "Recorded session starts: "
  ],
  "log.recent": [
    "Son 30 gün: ",
    "Davon letzte 30 Tage: ",
    "In the last 30 days: "
  ],
  "log.timeNote": [
    "Saatler: Türkiye · Mevcut geçmiş kayıtlar · Oturum bitişi yalnızca güvenilir kayıt varsa gösterilir",
    "Zeiten: Türkiye · Vorhandene historische Logs · Sitzungsende nur bei verlässlichem Ereignis",
    "Times: Türkiye · Existing historical logs · Session end shown only when reliably recorded"
  ],
  "log.event": [
    "Olay",
    "Ereignis",
    "Event"
  ],
  "log.eventsEmpty": [
    "Geçmiş olay kaydı yok.",
    "Keine bisherigen Ereignisse vorhanden.",
    "No historical events recorded."
  ],
  "log.signin": [
    "Giriş",
    "Anmeldung",
    "Sign-in"
  ],
  "log.signout": [
    "Çıkış",
    "Abmeldung",
    "Sign-out"
  ],
  "activity.app_open": [
    "Uygulama açıldı",
    "App geöffnet",
    "App opened"
  ],
  "activity.login": [
    "Giriş yapıldı",
    "Angemeldet",
    "Signed in"
  ],
  "activity.logout": [
    "Çıkış yapıldı",
    "Abgemeldet",
    "Signed out"
  ],
  "activity.announcement": [
    "Duyuru oluşturuldu veya değiştirildi",
    "Mitteilung erstellt oder geändert",
    "Announcement created or edited"
  ],
  "activity.person": [
    "Kişi bilgileri düzenlendi",
    "Personendaten bearbeitet",
    "Person details edited"
  ],
  "activity.person_purge": [
    "Kişi silindi",
    "Person gelöscht",
    "Person deleted"
  ],
  "activity.assignment_owner_transfer": [
    "Malik değişimi yapıldı",
    "Eigentümerwechsel durchgeführt",
    "Ownership transferred"
  ],
  "activity.assignment_add": [
    "Daire bağlantısı eklendi",
    "Wohnungszuordnung hinzugefügt",
    "Apartment assignment added"
  ],
  "activity.assignment_edit": [
    "Daire bağlantısı değiştirildi",
    "Wohnungszuordnung geändert",
    "Apartment assignment edited"
  ],
  "activity.assignment_remove": [
    "Daire bağlantısı kaldırıldı",
    "Wohnungszuordnung entfernt",
    "Apartment assignment removed"
  ],
  "activity.invite_created": [
    "Davet oluşturuldu",
    "Einladung erstellt",
    "Invitation created"
  ],
  "activity.payment_purpose_reclassification": [
    "Ödeme amacı değiştirildi",
    "Zahlungszweck geändert",
    "Payment purpose changed"
  ],
  "activity.import": [
    "Veriler içe aktarıldı",
    "Daten importiert",
    "Data imported"
  ],
  "activity.review_checked": [
    "Kontrol yapıldı",
    "Prüfung durchgeführt",
    "Review completed"
  ],
  "activity.expense_category_correction": [
    "Gider kategorisi düzeltildi",
    "Ausgabenkategorie korrigiert",
    "Expense category corrected"
  ],
  "activity.phone_login_verified": [
    "Giriş doğrulandı",
    "Anmeldung bestätigt",
    "Sign-in verified"
  ],
  "activity.whatsapp_invite_activated": [
    "Davet erişimi etkinleştirildi",
    "Einladungszugang aktiviert",
    "Invitation access activated"
  ],
  "owner.invalidDate": [
    "Geçerli bir tarih girin.",
    "Bitte ein gültiges Datum (JJJJ-MM-TT) eingeben.",
    "Enter a valid date (YYYY-MM-DD)."
  ],
  "owner.manualReview": [
    "Bazı çakışmalar için manuel kontrol gerekli.",
    "Einige Überschneidungen müssen noch manuell geprüft werden.",
    "Some overlaps still require manual review."
  ],
  "owner.autoCalculated": [
    "Otomatik hesaplandı",
    "Automatisch berechnet",
    "Automatically calculated"
  ],
  "owner.correctPeriod": [
    "Dönemi düzelt",
    "Zeitraum korrigieren",
    "Correct period"
  ],
  "finance.assignmentNeeded": [
    "seçim gerekli",
    "Zuordnungen offen",
    "assignments required"
  ],
  "finance.assigned": [
    "atandı",
    "zugeordnet",
    "assigned"
  ],
  "finance.archiveConfirm": [
    "Reddedilen taslak listeden kaldırılsın mı?",
    "Abgelehnten Entwurf aus der Arbeitsliste entfernen?",
    "Remove the rejected draft from the working list?"
  ],
  "finance.monthlyNote": [
    "Aylık aidat: dolu dairede kiracı, boş dairede malik. Birden çok kişi varsa seçin.",
    "Monatliches Hausgeld: bei bewohnter Wohnung der Mieter, bei leerer Wohnung der Eigentümer. Bei mehreren Personen bitte auswählen.",
    "Monthly dues: tenant for an occupied apartment, owner for a vacant apartment. Select the responsible person if there are several."
  ],
  "finance.extraNote": [
    "Bu ek borç için malik sorumludur. Birden çok malik varsa seçin.",
    "Für diese zusätzliche Forderung ist der Eigentümer verantwortlich. Bei mehreren Eigentümern bitte auswählen.",
    "The owner is responsible for this additional charge. Select the responsible owner if there are several."
  ],
  "finance.correctAllocation": [
    "Eşleştirmeyi düzelt",
    "Zuordnung korrigieren",
    "Correct allocation"
  ],
  "finance.invalidDebtorChange": [
    "Sorumlu değişikliği geçersiz.",
    "Ungültiger Wechsel der verantwortlichen Person.",
    "Invalid change of responsible person."
  ],
  "finance.debtorChanged": [
    "Bu borcun sorumlusu değişmiş. Yeniden kontrol edin.",
    "Die verantwortliche Person dieser Forderung hat sich geändert. Bitte erneut prüfen.",
    "The responsible person for this charge has changed. Please check again."
  ],
  "finance.correctPaymentsFirst": [
    "Önce ödeme eşleştirmelerini düzeltin.",
    "Korrigieren Sie zuerst die Zahlungszuordnungen.",
    "Correct payment allocations first."
  ],
  "finance.selectOtherDebtor": [
    "Başka sorumlu kişi seçin.",
    "Wählen Sie eine andere verantwortliche Person.",
    "Choose another responsible person."
  ],
  "finance.previewMissing": [
    "Önizleme bulunamadı.",
    "Vorschau nicht gefunden.",
    "Preview not found."
  ],
  "finance.unmatched": [
    "Eşleştirme açık",
    "Zuordnung offen",
    "Allocation pending"
  ],
  "budget.draft": [
    "Taslak",
    "Entwurf",
    "Draft"
  ],
  "budget.approved": [
    "Plan onaylandı",
    "Plan bestätigt",
    "Plan approved"
  ],
  "budget.cancelled": [
    "İptal",
    "Storniert",
    "Cancelled"
  ],
  "distribution.total": [
    "Toplamı paylaştır",
    "Gesamtbetrag verteilen",
    "Distribute total amount"
  ],
  "distribution.per_unit": [
    "Daire başına sabit tutar",
    "Fester Betrag je Wohnung",
    "Fixed amount per apartment"
  ],
  "distribution.shares": [
    "Arsa payına göre",
    "Nach Miteigentumsanteilen",
    "By ownership shares"
  ]
});
export const languages=Object.freeze(['tr','de','en']);
export const languageLocale=language=>({tr:'tr-TR',de:'de-DE',en:'en-GB'}[language]||'tr-TR');
export function messageFor(key,language='tr'){
 const row=Object.hasOwn(messages,key)?messages[key]:null;
 return row?row[languages.indexOf(language)]??row[0]:String(key);
}
export const hasMessage=key=>Object.hasOwn(messages,key);
export function enumMessage(namespace,value,language='tr'){
 const key=namespace+'.'+String(value??'');return hasMessage(key)?messageFor(key,language):String(value??'');
}
// Known accounting terms only, never arbitrary private/source content.
export const financeTerms=[
 ['Aidat','Hausgeld','Maintenance fee',['aidatı','aidat genel','monthly dues','maintenance fees']],
 ['Havuz','Pool','Pool',['havuz aidat']],
 ['Asansör','Aufzug','Elevator',[]],
 ['Demirbaş','Gemeinschaftliches Inventar','Common property assets',[]],
 ['Devir','Übernahme','Opening balance',[]],
 ['İcra','Vollstreckung','Enforcement',[]],
 ['Bakım','Wartung','Maintenance',[]],
 ['Asansör muayenesi','Aufzugsprüfung','Elevator inspection',[]],
 ['Bina kapısı bakımı','Wartung des Gebäudetors','Building gate maintenance',[]],
 ['Bina ve araç giriş kapısı bakımı','Wartung von Gebäude- und Fahrzeugtor','Building and vehicle gate maintenance',[]],
 ['Su dijital kafa','Digitaler Steuerkopf der Wasseraufbereitung','Digital water treatment control head',[]],
 ['Su bakımı','Wartung der Wasseranlage','Water system maintenance',[]],
 ['Su arıtma bakımı','Wartung der Wasseraufbereitung','Water treatment maintenance',[]],
 ['Su arıtma bakım onarım','Wartung und Reparatur der Wasseraufbereitung','Water treatment maintenance and repair',[]],
 ['Eski yönetimden devralınan bakiye','Übernommener Saldo der früheren Verwaltung','Balance carried over from former management',[]],
 ['kaynak icra bakiyesi','Vollstreckungssaldo laut Quelle','Enforcement balance per source',[]],
 ['Eski kiracı (blok yönetim teyidi)','Ehemaliger Mieter (Bestätigung der Blockverwaltung)','Former tenant (confirmed by block management)',[]],
 ['ödendi','bezahlt','paid',[]],
 ['Ay bazında belgesi olmayan açık bakiye','offener Rest ohne Monatsnachweis','Outstanding balance without monthly documentation',[]],
 ['Genel Gider / İşletme','Allgemeine Betriebs- und Verwaltungskosten','General operating expenses',[]],
 ['Bakım ve Onarım','Wartung und Reparatur','Maintenance and repair',[]],
 ['Diğer','Sonstiges','Other',[]],
 ['Temizlik','Reinigung','Cleaning',[]],
 ['Peyzaj','Gartenpflege','Landscaping',[]],
 ['Elektrik','Strom','Electricity',[]],
 ['Banka masrafı','Bankgebühren','Bank fees',[]],
 ['Transfer','Überweisung','Transfer',[]],
 ['İade','Erstattung','Refund',[]],
 ['Tahakkuk taslakları','Forderungsentwürfe','Charge drafts',[]]
];
// Exact legacy UI keys required by existing renderers.
export const legacyKeys=['finance.monthlyNote','finance.extraNote','finance.correctAllocation','finance.invalidDebtorChange','finance.debtorChanged','finance.correctPaymentsFirst','finance.selectOtherDebtor','finance.previewMissing'];
