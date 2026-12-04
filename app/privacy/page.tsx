"use client";

import Link from "next/link";
import { useContext } from "react";
import { LanguageContext, LanguageSelect } from "@/components/providers/language-provider";
import { LEGAL_CONTACT_EMAIL, LEGAL_CONTROLLER_NAME, LEGAL_LAST_UPDATED } from "@/lib/legal";
import { SITE_URL } from "@/lib/site";

type Section = { title: string; paragraphs?: string[]; items?: string[]; note?: string };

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
    title: "9. Başvuru",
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
    title: "9. How to apply",
    paragraphs: [
      `Send your request from your registered email address to ${LEGAL_CONTACT_EMAIL}. Requests are answered free of charge within 30 days. You can export your transactions as CSV and delete your account from Settings at any time. To request deletion without using the app: ${SITE_URL}/account-deletion`,
      "If you are not satisfied with the response, you may file a complaint with the Turkish Personal Data Protection Board.",
    ],
  },
];

export default function PrivacyPage() {
  const { language } = useContext(LanguageContext);
  const isTr = language === "tr";
  const sections = isTr ? tr : en;
  return <main className="legal" id="main-content" tabIndex={-1}>
    <header><Link href="/">BudgetBuddy</Link><LanguageSelect /></header>
    <h1>{isTr ? "Gizlilik Politikası ve KVKK Aydınlatma Metni" : "Privacy Policy and KVKK Notice"}</h1>
    <p className="legal-updated">{isTr ? `Son güncelleme: ${LEGAL_LAST_UPDATED.tr}` : `Last updated: ${LEGAL_LAST_UPDATED.en}`}</p>
    {sections.map((section) => <section key={section.title}>
      <h2>{section.title}</h2>
      {section.paragraphs?.map((paragraph) => <p key={paragraph}>{paragraph}</p>)}
      {section.items && <ul>{section.items.map((item) => <li key={item}>{item}</li>)}</ul>}
      {section.note && <p>{section.note}</p>}
    </section>)}
    <p><Link href="/terms">{isTr ? "Kullanım Koşulları" : "Terms of Use"}</Link></p>
  </main>;
}
