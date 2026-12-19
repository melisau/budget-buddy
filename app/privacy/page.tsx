"use client";

import Link from "next/link";
import { useContext } from "react";
import { LanguageContext, LanguageSelect } from "@/components/providers/language-provider";
import { LEGAL_CONTACT_EMAIL, LEGAL_CONTROLLER_ADDRESS, LEGAL_CONTROLLER_NAME, LEGAL_EU_REPRESENTATIVE, LEGAL_LAST_UPDATED } from "@/lib/legal";
import { SITE_URL } from "@/lib/site";

type Section = { title: string; paragraphs?: string[]; items?: string[]; note?: string };

/** Controller identity for the GDPR notice: name, then the address when one is set. */
const controller = [LEGAL_CONTROLLER_NAME, LEGAL_CONTROLLER_ADDRESS].filter(Boolean).join(", ");
/** Adds a paragraph only when its value is set. */
const when = (value: string | null, text: (value: string) => string) => (value ? [text(value)] : []);

const tr: Section[] = [
  {
    title: "1. Veri sorumlusu",
    paragraphs: [
      `6698 sayılı Kişisel Verilerin Korunması Kanunu ("KVKK") kapsamında veri sorumlusu ${LEGAL_CONTROLLER_NAME}'dır. Budget Buddy bireysel olarak geliştirilen ve işletilen bir uygulamadır.`,
      `Kişisel verilerinizle ilgili tüm talepleriniz için ${LEGAL_CONTACT_EMAIL} adresine yazabilirsiniz.`,
    ],
  },
  {
    title: "2. İşlenen kişisel veriler",
    items: [
      "Kimlik ve iletişim: ad, e-posta adresi, profil fotoğrafı (giriş yönteminize göre).",
      "Hesap tercihleri: dil ve para birimi.",
      "Finansal kayıtlar: sizin girdiğiniz hesaplar, gelir ve gider işlemleri, kategoriler, bütçeler, birikim hedefleri ve CSV ile aktardığınız veriler.",
      "Fiş bilgileri: mobil uygulamada tarayıp onayladığınız mağaza, tarih, tutar, KDV ve isteğe bağlı ürün satırları. Fotoğraf ve ham fiş metni telefonda işlenir, sunucuya gönderilmez.",
      "Fiş görselleri: bu özellik kapatılmadan önce işlemlere eklediğiniz JPG, PNG veya WEBP dosyaları.",
      "Aile grubu verileri: üyesi olduğunuz gruplar, roller, davetler, grupla paylaştığınız işlemler ve hedefler, harçlık planları, ortak alışveriş listeleri ve dilek listeleri.",
      "AI asistanı: sorduğunuz sorular, verilen yanıtlar ve sohbet geçmişi.",
      "Teknik veriler: oturum bilgileri, uygulama hata kayıtları (hata mesajı, sayfa yolu, tarayıcı bilgisi) ve kötüye kullanımı önlemek için IP adresi.",
    ],
    note: "Budget Buddy banka hesaplarınıza bağlanmaz, kart veya banka hesap numarası istemez ve para transferi yapamaz. Lütfen işlem açıklamalarına bu tür bilgileri yazmayın.",
  },
  {
    title: "3. İşleme amaçları ve hukuki sebepler",
    items: [
      "Hesabınızı oluşturmak, oturumunuzu yönetmek ve uygulamanın özelliklerini sunmak: sözleşmenin kurulması ve ifası (KVKK m. 5/2-c).",
      "Aile grubunda paylaştığınız verileri grup üyelerine göstermek: sözleşmenin ifası ve sizin paylaşım tercihiniz (m. 5/2-c).",
      "Güvenlik, hata tespiti, kötüye kullanımın ve aşırı isteklerin önlenmesi: meşru menfaat (m. 5/2-f).",
      "Yasal yükümlülüklerin yerine getirilmesi ve olası hukuki uyuşmazlıklar: m. 5/2-ç ve m. 5/2-e.",
    ],
  },
  {
    title: "4. Verilerin aktarıldığı hizmet sağlayıcılar",
    paragraphs: [
      "Uygulama aşağıdaki hizmet sağlayıcılarla çalışır; her biri yalnızca kendi görevi için gerekli veriyi işler. Hesabınız ve finans kayıtlarınız Türkiye'deki sunucuda saklanır. Aşağıdaki diğer sağlayıcıların sunucuları Türkiye dışında (ABD ve/veya Avrupa Birliği) bulunduğundan, her maddede belirtilen veriler yurt dışına aktarılır. Aktarımlar KVKK m. 9'da öngörülen güvencelere dayanır ve hizmetin sunulması için zorunludur.",
    ],
    items: [
      "E-posta gönderim hizmeti (Resend): hesap doğrulama, şifre sıfırlama ve bildirim e-postalarının (bütçe ve hedef özetleri, aile daveti) iletilmesi. E-posta adresiniz ve e-postanın içeriği gönderilir; bildirim e-postalarını Ayarlar bölümünden kapatabilirsiniz.",
      "Keyubu: uygulamanın, giriş sisteminin, veritabanının ve dosyaların (profil fotoğrafı, eski fiş görselleri) barındırıldığı sunucu. Sunucu Türkiye'dedir.",
      "Backblaze: yedeklerin sunucu dışındaki kopyası. Yedekler gönderilmeden önce sunucuda şifrelenir.",
      "Supabase: önceki barındırma hizmeti. Taşımadan önceki verilerin kopyası, kapatılana kadar Avrupa Birliği'nde kalır.",
      "Groq: AI asistanının yanıt üretmesi. Yalnızca sorunuz ve sorunun yanıtlanması için gereken özet finans bilgisi gönderilir.",
      "Sentry: hata izleme. Yalnızca uygulama içi kullanıcı numaranız gönderilir; adınız ve e-postanız gönderilmez.",
    ],
  },
  {
    title: "5. Saklama süresi",
    paragraphs: [
      "Verileriniz hesabınız açık olduğu sürece saklanır. Hesabınızı Ayarlar bölümünden sildiğinizde giriş hesabınız, kişisel finans kayıtlarınız, sahibi olduğunuz aile grupları ve fiş görselleriniz silinir. Başka üyelerin oluşturduğu aile grubu işlemleri o üyelerin kaydı olarak kalır. Silinen veriler yedeklerde en fazla yaklaşık 60 gün daha kalabilir.",
      "Hata kayıtları ve sistem günlükleri güvenlik ve hata giderme amacıyla en fazla 90 gün tutulur ve ardından otomatik olarak silinir. Yasal bir saklama yükümlülüğü bulunan veriler ilgili süre boyunca saklanır.",
    ],
  },
  {
    title: "6. Güvenlik",
    paragraphs: [
      "Veritabanına tarayıcıdan doğrudan erişim kapalıdır; tüm istekler sunucuda kimliğiniz ve yetkiniz doğrulandıktan sonra işlenir. Fiş görselleri özel depolamada tutulur ve yalnızca 60 saniye geçerli bağlantılarla gösterilir. Tüm bağlantılar şifrelidir (HTTPS).",
      "Verilerinize yalnızca sunucuyu yöneten kişiler teknik olarak erişebilir. Bu erişim yalnızca sizin başlattığınız bir destek talebi için, izninizi aldıktan sonra, salt okunur olarak ve talebin gerektirdiği kayıtlarla sınırlı kullanılır. Veritabanına elle yapılan her erişim, kimin ve ne zaman yaptığıyla birlikte kaydedilir ve bu kayıtlar 90 gün saklanır.",
    ],
  },
  {
    title: "7. Çerezler",
    paragraphs: [
      "Yalnızca oturumunuzu sürdürmek ve dil tercihinizi hatırlamak için zorunlu çerezler ve tarayıcı depolaması kullanılır. Reklam veya izleme çerezi kullanılmaz.",
    ],
  },
  {
    title: "8. KVKK kapsamındaki haklarınız",
    paragraphs: ["KVKK m. 11 uyarınca veri sorumlusuna başvurarak şunları talep edebilirsiniz:"],
    items: [
      "Kişisel verilerinizin işlenip işlenmediğini öğrenme ve işlenmişse bilgi talep etme,",
      "İşlenme amacını ve amacına uygun kullanılıp kullanılmadığını öğrenme,",
      "Yurt içinde veya yurt dışında aktarıldığı üçüncü kişileri bilme,",
      "Eksik veya yanlış işlenmişse düzeltilmesini isteme,",
      "Silinmesini veya yok edilmesini isteme,",
      "Düzeltme ve silme işlemlerinin aktarıldığı üçüncü kişilere bildirilmesini isteme,",
      "Yalnızca otomatik sistemlerle yapılan analiz sonucu aleyhinize bir sonuç çıkmasına itiraz etme,",
      "Kanuna aykırı işleme nedeniyle zarara uğramanız hâlinde zararın giderilmesini talep etme.",
    ],
  },
  {
    title: "9. Avrupa Birliği'ndeki kullanıcılar için (GDPR)",
    paragraphs: [
      `Budget Buddy'yi Avrupa Birliği veya Avrupa Ekonomik Alanı'ndan kullanıyorsanız, kişisel verileriniz için AB Genel Veri Koruma Tüzüğü (GDPR) de geçerlidir. Veri sorumlusu: ${controller}. İletişim: ${LEGAL_CONTACT_EMAIL}.`,
      ...when(LEGAL_EU_REPRESENTATIVE, (value) => `AB'deki temsilcimiz (GDPR m. 27): ${value}.`),
      "Verilerinizi aşağıdaki hukuki sebeplere dayanarak işleriz:",
    ],
    items: [
      "Hesabınız, oturumunuz, uygulamanın özellikleri, AI asistanı, bildirim e-postaları ve aile grubunda paylaşmayı seçtiğiniz veriler: sözleşmenin ifası (GDPR m. 6/1-b).",
      "Güvenlik, hata tespiti ve izleme, kötüye kullanımın ve aşırı isteklerin önlenmesi: güvenli ve çalışan bir hizmet sunma konusundaki meşru menfaatimiz (m. 6/1-f).",
      "Yasal yükümlülüklerin yerine getirilmesi: m. 6/1-c.",
    ],
    note: "Hesap oluşturmak için e-posta adresiniz gereklidir; o olmadan uygulamayı kullanamazsınız. Verileriniz Türkiye'deki sunucuda saklanır ve 4. bölümdeki bazı sağlayıcılar verileri ABD'de işler. Avrupa Komisyonu Türkiye için bir yeterlilik kararı vermemiştir. Verilerinizi nerede işlenirse işlensin GDPR'ın korumalarıyla işleriz. Hakkınızda hukuki sonuç doğuran otomatik karar verilmez. GDPR m. 15-21 uyarınca verilerinize erişme, düzeltme, silme, işlemeyi kısıtlama, verilerinizi taşınabilir biçimde alma (Ayarlar'daki CSV dışa aktarma) ve meşru menfaate dayanan işlemeye itiraz etme hakkınız vardır. Ayrıca özellikle yaşadığınız veya çalıştığınız AB ülkesindeki bir veri koruma denetim makamına şikâyette bulunabilirsiniz (m. 77).",
  },
  {
    title: "10. Başvuru",
    paragraphs: [
      `Taleplerinizi kayıtlı e-posta adresinizden ${LEGAL_CONTACT_EMAIL} adresine iletebilirsiniz. Başvurular en geç 30 gün içinde ücretsiz olarak yanıtlanır. İşlem verilerinizi Ayarlar bölümünden CSV olarak dışa aktarabilir, hesabınızı da aynı bölümden silebilirsiniz. Uygulamayı kullanmadan hesap silme talebi için: ${SITE_URL}/account-deletion`,
      "Başvurunuzun sonucundan memnun kalmazsanız Kişisel Verileri Koruma Kurulu'na şikâyette bulunabilirsiniz.",
    ],
  },
];

const en: Section[] = [
  {
    title: "1. Data controller",
    paragraphs: [
      `Under the Turkish Personal Data Protection Law No. 6698 ("KVKK"), the data controller is ${LEGAL_CONTROLLER_NAME}. Budget Buddy is developed and operated by an individual.`,
      `For any request about your personal data, write to ${LEGAL_CONTACT_EMAIL}.`,
    ],
  },
  {
    title: "2. Personal data we process",
    items: [
      "Identity and contact: name, email address, profile photo (depending on how you sign in).",
      "Account preferences: language and currency.",
      "Financial records you enter: accounts, income and expense transactions, categories, budgets, savings goals and CSV imports.",
      "Receipt details: the merchant, date, amount, tax and optional item lines you scan and confirm in the mobile app. The photo and raw receipt text are processed on your phone and are not sent to the server.",
      "Receipt images: JPG, PNG or WEBP files you attached to transactions before this feature was retired.",
      "Family group data: groups you belong to, roles, invitations, transactions and goals you share with a group, allowance plans, shared shopping lists and wishlists.",
      "AI assistant: your questions, the answers and conversation history.",
      "Technical data: session information, application error reports (error message, page path, browser details) and IP address for abuse prevention.",
    ],
    note: "Budget Buddy does not connect to your bank, never asks for card or bank account numbers and cannot move money. Please do not put such details in transaction descriptions.",
  },
  {
    title: "3. Purposes and legal grounds",
    items: [
      "Creating your account, managing your session and providing the app's features: performance of a contract (KVKK Art. 5/2-c).",
      "Showing data you share with a family group to its members: performance of a contract and your sharing choice (Art. 5/2-c).",
      "Security, error detection and preventing abuse or excessive requests: legitimate interest (Art. 5/2-f).",
      "Complying with legal obligations and handling legal claims: Art. 5/2-ç and Art. 5/2-e.",
    ],
  },
  {
    title: "4. Service providers and transfers abroad",
    paragraphs: [
      "The app relies on the providers below, each processing only what its role requires. Your account and financial records are stored on a server in Türkiye. The other providers' servers are located outside Türkiye (the United States and/or the European Union), so the data named in each item is transferred abroad. Transfers rely on the safeguards set out in KVKK Art. 9 and are necessary to provide the service.",
    ],
    items: [
      "Email delivery (Resend): sending account verification, password reset and notification emails (budget and goal summaries, family invitations). Your email address and the content of the email are sent; you can turn notification emails off in Settings.",
      "Keyubu: the server that hosts the app, the sign-in system, the database and files (profile photos, older receipt images). The server is located in Türkiye.",
      "Backblaze: an off-site copy of backups. Backups are encrypted on our server before they are sent.",
      "Supabase: the previous hosting service. A copy of the data from before the move stays in the European Union until it is closed.",
      "Groq: generating AI assistant answers. Only your question and the summary financial data needed to answer it are sent.",
      "Sentry: error monitoring. Only your internal user ID is sent, never your name or email.",
    ],
  },
  {
    title: "5. Retention",
    paragraphs: [
      "Your data is kept while your account is open. When you delete your account from Settings, your sign-in account, personal financial records, family groups you own and your receipt images are deleted. Family transactions created by other members remain as their records. Deleted data can stay in backups for up to about 60 more days.",
      "Error reports and system logs are kept for up to 90 days for security and troubleshooting and are then deleted automatically. Data subject to a legal retention obligation is kept for the required period.",
    ],
  },
  {
    title: "6. Security",
    paragraphs: [
      "The database cannot be accessed directly from the browser; every request is processed on the server after your identity and permissions are verified. Receipt images are kept in private storage and shown only through links valid for 60 seconds. All connections are encrypted (HTTPS).",
      "Only the people who run the server can technically access your data. They use this access only for a support request you start, after you give permission, read-only, and limited to the records the request needs. Every manual access to the database is recorded with who made it and when, and these records are kept for 90 days.",
    ],
  },
  {
    title: "7. Cookies",
    paragraphs: [
      "Only essential cookies and browser storage are used, to keep you signed in and remember your language. No advertising or tracking cookies are used.",
    ],
  },
  {
    title: "8. Your rights under KVKK",
    paragraphs: ["Under KVKK Art. 11 you may ask the data controller to:"],
    items: [
      "Confirm whether your personal data is processed and request information about it,",
      "Tell you the purpose of processing and whether it is used accordingly,",
      "Name the third parties in Türkiye or abroad it is transferred to,",
      "Correct incomplete or inaccurate data,",
      "Delete or destroy your data,",
      "Notify corrections and deletions to the third parties it was transferred to,",
      "Reconsider an outcome against you that results solely from automated analysis,",
      "Compensate damage caused by unlawful processing.",
    ],
  },
  {
    title: "9. Users in the European Union (GDPR)",
    paragraphs: [
      `If you use Budget Buddy from the European Union or the European Economic Area, the EU General Data Protection Regulation (GDPR) also applies to your personal data. The controller is ${controller}. Contact: ${LEGAL_CONTACT_EMAIL}.`,
      ...when(LEGAL_EU_REPRESENTATIVE, (value) => `Our representative in the EU (GDPR Art. 27): ${value}.`),
      "We process your data on these legal grounds:",
    ],
    items: [
      "Your account, your session, the app's features, the AI assistant, notification emails and the data you choose to share with a family group: performance of a contract (GDPR Art. 6(1)(b)).",
      "Security, error detection and monitoring, and preventing abuse or excessive requests: our legitimate interest in running a secure, working service (Art. 6(1)(f)).",
      "Complying with legal obligations: Art. 6(1)(c).",
    ],
    note: "An email address is needed to create an account; without it you cannot use the app. Your data is stored on a server in Türkiye, and some providers in section 4 process data in the United States. The European Commission has not issued an adequacy decision for Türkiye. We apply the protections of the GDPR to your data wherever it is processed. No decision with legal effect is made about you by automated means alone. Under GDPR Art. 15-21 you have the right to access, correct and delete your data, to restrict its processing, to receive it in a portable format (the CSV export in Settings) and to object to processing based on legitimate interest. You may also lodge a complaint with a data protection supervisory authority, in particular in the EU country where you live or work (Art. 77).",
  },
  {
    title: "10. How to apply",
    paragraphs: [
      `Send your request from your registered email address to ${LEGAL_CONTACT_EMAIL}. Requests are answered free of charge within 30 days. You can export your transactions as CSV and delete your account from Settings at any time. To request deletion without using the app: ${SITE_URL}/account-deletion`,
      "If you are not satisfied with the response, you may file a complaint with the Turkish Personal Data Protection Board.",
    ],
  },
];

const de: Section[] = [
  {
    title: "1. Verantwortliche",
    paragraphs: [
      `Verantwortliche im Sinne der Datenschutz-Grundverordnung (DSGVO) und des türkischen Datenschutzgesetzes Nr. 6698 („KVKK“) ist ${controller}. Budget Buddy wird von einer Einzelperson entwickelt und betrieben.`,
      ...when(LEGAL_EU_REPRESENTATIVE, (value) => `Vertreter in der EU (Art. 27 DSGVO): ${value}.`),
      `Für alle Anfragen zu Ihren personenbezogenen Daten schreiben Sie an ${LEGAL_CONTACT_EMAIL}.`,
    ],
  },
  {
    title: "2. Welche Daten wir verarbeiten",
    items: [
      "Identität und Kontakt: Name, E-Mail-Adresse, Profilfoto (je nach Anmeldeart).",
      "Kontoeinstellungen: Sprache und Währung.",
      "Finanzdaten, die Sie eingeben: Konten, Einnahmen und Ausgaben, Kategorien, Budgets, Sparziele und per CSV importierte Daten.",
      "Belegdaten: Händler, Datum, Betrag, Steuer und optionale Artikelzeilen, die Sie in der mobilen App scannen und bestätigen. Foto und Rohtext des Belegs werden auf Ihrem Telefon verarbeitet und nicht an den Server gesendet.",
      "Belegbilder: JPG-, PNG- oder WEBP-Dateien, die Sie Buchungen angehängt haben, bevor diese Funktion eingestellt wurde.",
      "Daten der Familiengruppe: Gruppen, denen Sie angehören, Rollen, Einladungen, mit der Gruppe geteilte Buchungen und Ziele, Taschengeldpläne, gemeinsame Einkaufslisten und Wunschlisten.",
      "KI-Assistent: Ihre Fragen, die Antworten und der Gesprächsverlauf.",
      "Technische Daten: Sitzungsdaten, Fehlerberichte der App (Fehlermeldung, Seitenpfad, Browserangaben) und die IP-Adresse zur Missbrauchsabwehr.",
    ],
    note: "Budget Buddy verbindet sich nicht mit Ihrer Bank, fragt nie nach Karten- oder Kontonummern und kann kein Geld bewegen. Bitte tragen Sie solche Angaben nicht in Buchungsbeschreibungen ein.",
  },
  {
    title: "3. Zwecke und Rechtsgrundlagen",
    items: [
      "Ihr Konto, Ihre Sitzung, die Funktionen der App, der KI-Assistent, Benachrichtigungs-E-Mails und die Daten, die Sie mit einer Familiengruppe teilen: Vertragserfüllung (Art. 6 Abs. 1 lit. b DSGVO; Art. 5 Abs. 2 lit. c KVKK).",
      "Sicherheit, Fehlererkennung und -überwachung sowie Schutz vor Missbrauch und übermäßigen Anfragen: unser berechtigtes Interesse an einem sicheren, funktionierenden Dienst (Art. 6 Abs. 1 lit. f DSGVO; Art. 5 Abs. 2 lit. f KVKK).",
      "Erfüllung rechtlicher Pflichten und Geltendmachung oder Abwehr von Rechtsansprüchen: Art. 6 Abs. 1 lit. c und f DSGVO; Art. 5 Abs. 2 lit. ç und e KVKK.",
    ],
    note: "Für ein Konto ist eine E-Mail-Adresse erforderlich; ohne sie können Sie die App nicht nutzen. Es findet keine ausschließlich automatisierte Entscheidung mit rechtlicher Wirkung für Sie statt.",
  },
  {
    title: "4. Dienstleister und Übermittlung in Drittländer",
    paragraphs: [
      "Die App nutzt die folgenden Dienstleister; jeder verarbeitet nur, was seine Aufgabe erfordert. Ihr Konto und Ihre Finanzdaten werden auf einem Server in der Türkei gespeichert. Die Server der übrigen Dienstleister stehen außerhalb der Türkei (in den USA und/oder der Europäischen Union); die jeweils genannten Daten werden dorthin übermittelt.",
      "Die Europäische Kommission hat für die Türkei keinen Angemessenheitsbeschluss erlassen. Wir wenden die Schutzvorschriften der DSGVO auf Ihre Daten an, gleich wo sie verarbeitet werden.",
    ],
    items: [
      "E-Mail-Versand (Resend): Versand von Bestätigungs-, Passwort- und Benachrichtigungs-E-Mails (Budget- und Zielübersichten, Familieneinladungen). Ihre E-Mail-Adresse und der Inhalt der E-Mail werden übermittelt; Benachrichtigungs-E-Mails können Sie in den Einstellungen abschalten.",
      "Keyubu: der Server, auf dem die App, die Anmeldung, die Datenbank und Dateien (Profilfotos, ältere Belegbilder) betrieben werden. Der Server steht in der Türkei.",
      "Backblaze: eine externe Kopie der Sicherungen. Die Sicherungen werden vor dem Versand auf unserem Server verschlüsselt.",
      "Supabase: der frühere Hosting-Dienst. Eine Kopie der Daten von vor dem Umzug bleibt bis zur Schließung in der Europäischen Union.",
      "Groq: Erstellung der Antworten des KI-Assistenten. Übermittelt werden nur Ihre Frage und die zusammengefassten Finanzdaten, die zur Beantwortung nötig sind.",
      "Sentry: Fehlerüberwachung. Übermittelt wird nur Ihre interne Nutzer-ID, nie Ihr Name oder Ihre E-Mail-Adresse.",
    ],
  },
  {
    title: "5. Speicherdauer",
    paragraphs: [
      "Ihre Daten werden gespeichert, solange Ihr Konto besteht. Wenn Sie Ihr Konto in den Einstellungen löschen, werden Ihr Anmeldekonto, Ihre persönlichen Finanzdaten, Familiengruppen, deren Inhaberin oder Inhaber Sie sind, und Ihre Belegbilder gelöscht. Buchungen in Familiengruppen, die andere Mitglieder angelegt haben, bleiben als deren Daten bestehen. Gelöschte Daten können noch bis zu etwa 60 Tage in Sicherungen vorhanden sein.",
      "Fehlerberichte und Systemprotokolle werden für Sicherheit und Fehlerbehebung höchstens 90 Tage aufbewahrt und danach automatisch gelöscht. Daten, für die eine gesetzliche Aufbewahrungspflicht gilt, werden für die vorgeschriebene Dauer aufbewahrt.",
    ],
  },
  {
    title: "6. Sicherheit",
    paragraphs: [
      "Auf die Datenbank kann nicht direkt aus dem Browser zugegriffen werden; jede Anfrage wird auf dem Server erst nach Prüfung Ihrer Identität und Berechtigung verarbeitet. Belegbilder liegen in privatem Speicher und werden nur über Links angezeigt, die 60 Sekunden gültig sind. Alle Verbindungen sind verschlüsselt (HTTPS).",
      "Technisch können nur die Personen, die den Server betreiben, auf Ihre Daten zugreifen. Sie nutzen diesen Zugriff nur für eine Support-Anfrage, die Sie selbst stellen, nach Ihrer Zustimmung, nur lesend und beschränkt auf die dafür nötigen Daten. Jeder manuelle Zugriff auf die Datenbank wird mit Person und Zeitpunkt protokolliert; diese Protokolle werden 90 Tage aufbewahrt.",
    ],
  },
  {
    title: "7. Cookies",
    paragraphs: [
      "Es werden nur technisch notwendige Cookies und Browserspeicher verwendet, um Sie angemeldet zu halten und Ihre Sprache zu speichern. Es gibt keine Werbe- oder Tracking-Cookies.",
    ],
  },
  {
    title: "8. Ihre Rechte nach der DSGVO",
    paragraphs: ["Sie haben das Recht auf:"],
    items: [
      "Auskunft über Ihre gespeicherten Daten (Art. 15 DSGVO),",
      "Berichtigung unrichtiger oder unvollständiger Daten (Art. 16),",
      "Löschung Ihrer Daten (Art. 17),",
      "Einschränkung der Verarbeitung (Art. 18),",
      "Datenübertragbarkeit (Art. 20); Ihre Buchungen können Sie jederzeit in den Einstellungen als CSV exportieren,",
      "Widerspruch gegen Verarbeitungen, die auf unserem berechtigten Interesse beruhen (Art. 21),",
      "Beschwerde bei einer Datenschutz-Aufsichtsbehörde, insbesondere in dem EU-Staat, in dem Sie wohnen oder arbeiten (Art. 77).",
    ],
  },
  {
    title: "9. Rechte nach dem türkischen KVKK",
    paragraphs: [
      "Nach Art. 11 KVKK können Sie außerdem erfahren, ob und zu welchem Zweck Ihre Daten verarbeitet werden und an welche Dritten im In- oder Ausland sie übermittelt werden, die Berichtigung, Löschung oder Vernichtung verlangen und dass Dritte darüber informiert werden, einem nachteiligen Ergebnis einer ausschließlich automatisierten Auswertung widersprechen und Ersatz eines Schadens aus rechtswidriger Verarbeitung verlangen. Sie können sich auch bei der türkischen Datenschutzbehörde (Kişisel Verileri Koruma Kurulu) beschweren.",
    ],
  },
  {
    title: "10. So stellen Sie eine Anfrage",
    paragraphs: [
      `Senden Sie Ihre Anfrage von Ihrer registrierten E-Mail-Adresse an ${LEGAL_CONTACT_EMAIL}. Anfragen werden kostenlos innerhalb von 30 Tagen beantwortet. Ihr Konto können Sie jederzeit in den Einstellungen löschen. Löschung beantragen, ohne die App zu nutzen: ${SITE_URL}/account-deletion`,
    ],
  },
];

export default function PrivacyPage() {
  const { language } = useContext(LanguageContext);
  const page = language === "tr"
    ? { sections: tr, title: "Gizlilik Politikası ve KVKK Aydınlatma Metni", updated: `Son güncelleme: ${LEGAL_LAST_UPDATED.tr}`, terms: "Kullanım Koşulları" }
    : language === "de"
      ? { sections: de, title: "Datenschutzerklärung (DSGVO) und KVKK-Hinweis", updated: `Stand: ${LEGAL_LAST_UPDATED.de}`, terms: "Nutzungsbedingungen" }
      : { sections: en, title: "Privacy Policy and KVKK Notice", updated: `Last updated: ${LEGAL_LAST_UPDATED.en}`, terms: "Terms of Use" };
  return <main className="legal" id="main-content" tabIndex={-1}>
    <header><Link href="/">BudgetBuddy</Link><LanguageSelect /></header>
    <h1>{page.title}</h1>
    <p className="legal-updated">{page.updated}</p>
    {page.sections.map((section) => <section key={section.title}>
      <h2>{section.title}</h2>
      {section.paragraphs?.map((paragraph) => <p key={paragraph}>{paragraph}</p>)}
      {section.items && <ul>{section.items.map((item) => <li key={item}>{item}</li>)}</ul>}
      {section.note && <p>{section.note}</p>}
    </section>)}
    <p><Link href="/terms">{page.terms}</Link></p>
  </main>;
}
