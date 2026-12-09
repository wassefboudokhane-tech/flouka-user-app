enum AppLang { fr, ar }

class L10n {
  const L10n(this.lang);
  final AppLang lang;

  bool get isAr => lang == AppLang.ar;
  bool get isRtl => isAr;
  String get code => isAr ? 'ar' : 'fr';

  static const fr = L10n(AppLang.fr);
  static const ar = L10n(AppLang.ar);

  String get appName => 'Flouka';
  String get tagline =>
      isAr ? 'رأيته عندهم، وجدته عند العلامة.' : 'Vu chez eux, trouvé chez la marque.';
  String get taglineHint =>
      isAr ? 'شعار مؤقت، بانتظار التأكيد' : 'Accroche provisoire, à valider';
  String get taglineSub => isAr
      ? 'صنّاع المحتوى في تونس يرتّبون ما يحبّونه في مجموعات. نقرة واحدة تنقلك إلى موقع العلامة.'
      : 'Les créateurs tunisiens rangent leurs coups de cœur en collections. Un clic, et tu es chez la marque.';

  String get createShop => isAr ? 'أنشئ متجري' : 'CRÉER MA BOUTIQUE';
  String get iAmBrand => isAr ? 'أنا علامة تجارية' : 'JE SUIS UNE MARQUE';
  String get creatorsToFollow => isAr ? 'صنّاع محتوى للمتابعة' : 'Créateurs à suivre';
  String get collectionsNow => isAr ? 'مجموعات الآن' : 'Collections du moment';
  String get follow => isAr ? 'متابعة' : 'SUIVRE';
  String get following => isAr ? 'تتابع' : 'ABONNÉ';
  String get navHome => isAr ? 'الرئيسية' : 'Accueil';
  String get navFav => isAr ? 'المفضلة' : 'Favoris';
  String get navGifts => isAr ? 'هدايا' : 'Cadeaux';
  String get navShop => isAr ? 'متجري' : 'Boutique';
  String get navStats => isAr ? 'إحصاءات' : 'Stats';
  String get navProfile => isAr ? 'الملف' : 'Profil';
  String get navProducts => isAr ? 'المنتجات' : 'Produits';
  String get navCreators => isAr ? 'صنّاع المحتوى' : 'Créateurs';
  String get search => isAr ? 'بحث' : 'Recherche';
  String get menu => isAr ? 'القائمة' : 'Menu';
  String get back => isAr ? 'رجوع' : 'Retour';
  String get share => isAr ? 'مشاركة' : 'Partager';
  String get language => isAr ? 'اللغة' : 'Langue';
  String get french => 'Français';
  String get arabic => 'العربية';

  String get selectedBy => isAr ? 'اختيارات' : 'Sélectionné par';
  String get seeAtBrand => isAr ? 'عرض لدى العلامة' : 'VOIR CHEZ LA MARQUE';
  String seeAt(String brand) =>
      isAr ? 'عرض لدى $brand' : 'VOIR CHEZ ${brand.toUpperCase()}';
  String get commissionNote =>
      isAr ? 'قد يحصل صانع المحتوى على عمولة.' : 'Le créateur peut toucher une commission.';
  String get payAtBrand => isAr
      ? 'الدفع لدى البائع عند التسليم'
      : 'Paiement chez la marque, à la livraison';
  String creatorsCount(int n) =>
      isAr ? '$n منشئ محتوى' : '$n créateurs';
  String recommendedBy(int n) =>
      isAr ? 'موصى به من $n منشئ محتوى' : 'Recommandé par $n créateurs';
  String get description => isAr ? 'الوصف' : 'DESCRIPTION';
  String get moreInCollection => isAr ? 'في المجموعة' : 'DANS LA COLLECTION';
  String get visitBrandSite => isAr ? 'زيارة موقع العلامة' : 'VISITER LE SITE DE LA MARQUE';
  String get shareCollection => isAr ? 'مشاركة المجموعة' : 'PARTAGER LA COLLECTION';
  String get seeCreatorShop => isAr ? 'عرض متجر الصانع' : 'Voir la boutique';
  String get collection => isAr ? 'مجموعة' : 'Collection';
  String get brand => isAr ? 'العلامة' : 'Marque';
  String get notPartner =>
      isAr ? 'العلامة ليست شريكة بعد على فلوكة' : 'Marque pas encore sur Flouka';
  String get priceOnSite =>
      isAr ? 'السعر على موقع العلامة' : 'Prix sur le site de la marque';
  String get linkBroken =>
      isAr ? 'الرابط غير متاح لدى العلامة' : 'Lien indisponible chez la marque';
  String get dt => isAr ? 'د.ت' : 'DT';
  String price(String amount) => isAr ? '$amount د.ت' : '$amount DT';

  String get tabAll => isAr ? 'الكل' : 'TOUT';
  String get tabProducts => isAr ? 'منتجات' : 'PRODUITS';
  String get tabCreators => isAr ? 'صنّاع المحتوى' : 'CRÉATEURS';
  String get tabBrands => isAr ? 'علامات' : 'MARQUES';
  String get tabNew => isAr ? 'الجديد' : 'NOUVEAUTÉS';
  String get tabGifts => isAr ? 'للهدية' : 'À OFFRIR';
  String get tabByBrand => isAr ? 'حسب العلامة' : 'PAR MARQUE';

  String get searchHint => isAr ? 'ابحث عن صانع أو علامة أو منتج' : 'Créateur, marque ou produit';
  String get noResults => isAr ? 'لا نتائج' : 'Aucun résultat';
  String get suggestBrand => isAr ? 'اقترح علامة' : 'Propose une marque';
  String get emptyFav => isAr ? 'لا مفضّلات بعد' : 'Pas encore de favoris';
  String get emptyGifts => isAr ? 'لا مجموعات هدايا بعد' : 'Pas encore de collections cadeaux';
  String get emptyShop => isAr ? 'يحضّر اختياره' : 'prépare sa sélection';

  String get loginTitle => isAr ? 'متجر ما تحبّ، في رابط واحد.' : 'Ta boutique de coups de cœur, en un lien.';
  String get roleCreator => isAr ? 'أنا صانع محتوى' : 'JE SUIS CRÉATEUR';
  String get roleBrand => isAr ? 'أنا علامة تجارية' : 'JE SUIS UNE MARQUE';
  String get phone => isAr ? 'رقم الهاتف' : 'Numéro de téléphone';
  String get sendSms => isAr ? 'استلام رمز عبر رسالة' : 'RECEVOIR UN CODE PAR SMS';
  String get or => isAr ? 'أو' : 'ou';
  String get continueGoogle => isAr ? 'المتابعة عبر غوغل' : 'CONTINUER AVEC GOOGLE';
  String get continueApple => isAr ? 'المتابعة عبر آبل' : 'CONTINUER AVEC APPLE';
  String get continueEmail => isAr ? 'المتابعة عبر البريد' : 'CONTINUER AVEC UN E-MAIL';
  String get nextOtp => isAr ? 'الخطوة التالية: رمز من 6 أرقام' : 'Étape suivante : code à 6 chiffres';
  String get legalContinue => isAr
      ? 'بالمتابعة، أنت توافق على الشروط وسياسة الخصوصية.'
      : 'En continuant, tu acceptes les conditions et la politique de confidentialité.';
  String get otpWrong => isAr ? 'رمز غير صحيح' : 'Code incorrect';
  String get email => isAr ? 'البريد الإلكتروني' : 'E-mail';

  String get igTitle => isAr ? 'حسابك على إنستغرام' : 'Ton compte Instagram';
  String get igBody => isAr
      ? 'نسترجع صورتك واسمك ونبذتك العامة. يمكنك تعديل كل شيء لاحقاً.'
      : 'On récupère ta photo, ton nom et ta bio publics. Tu pourras tout modifier.';
  String get igHandle => isAr ? 'اسم المستخدم' : 'Nom d’utilisateur';
  String get found => isAr ? 'الحساب موجود' : 'Compte trouvé';
  String get floukaLink => isAr ? 'رابط فلوكة' : 'Ton lien Flouka';
  String get available => isAr ? 'متاح' : 'Disponible';
  String get continueLabel => isAr ? 'متابعة' : 'CONTINUER';
  String get noInstagram => isAr ? 'ليس لدي إنستغرام' : 'Je n’ai pas Instagram';
  String get stepIg => 'Instagram';
  String get stepPage => isAr ? 'صفحتك' : 'Ta page';
  String get stepProduct => isAr ? 'أول منتج' : '1er produit';

  String get addProduct => isAr ? 'إضافة منتج' : 'Ajouter un produit';
  String get productUrl => isAr ? 'رابط المنتج لدى العلامة' : 'Lien du produit chez la marque';
  String get recognized => isAr ? 'تم التعرّف على المنتج' : 'Produit reconnu';
  String get yourNote => isAr ? 'رأيك (اختياري)' : 'Ton avis (facultatif)';
  String get section => isAr ? 'القسم' : 'Section';
  String get addToShop => isAr ? 'إضافة إلى متجري' : 'AJOUTER À MA BOUTIQUE';
  String get parseError => isAr
      ? 'الرابط غير معروف: يمكنك إدخال الصورة والعنوان والسعر يدوياً.'
      : 'Lien non reconnu : on te propose de remplir photo, titre et prix à la main.';
  String get partnerCommission => isAr ? 'علامة شريكة · عمولة 10٪' : 'Marque partenaire · commission 10 %';
  String get notPartnerWarn => isAr
      ? 'علامة غير شريكة: بلا عمولة.'
      : 'Marque non partenaire : produit ajouté sans commission.';

  String get myShop => isAr ? 'متجري' : 'Ma boutique';
  String get preview => isAr ? 'معاينة' : 'Aperçu';
  String get sections => isAr ? 'أقسام' : 'SECTIONS';
  String get collections => isAr ? 'مجموعات' : 'COLLECTIONS';
  String get products => isAr ? 'منتجات' : 'PRODUITS';
  String get newSection => isAr ? '+ قسم جديد' : '+ NOUVELLE SECTION';
  String get reorderHint => isAr
      ? 'اسحب لإعادة الترتيب. العين تخفي قسماً دون حذفه.'
      : 'Glisse pour réordonner. L’œil masque une section sans la supprimer.';

  String get dashboard => isAr ? 'لوحة التحكم' : 'Tableau de bord';
  String get clicksToBrands => isAr ? 'نقرات نحو العلامات' : 'Clics vers les marques';
  String get shopViews => isAr ? 'مشاهدات متجرك' : 'Vues de ta boutique';
  String get clickRate => isAr ? 'معدل النقر' : 'Taux de clic';
  String get commissions => isAr ? 'العمولات' : 'Commissions';
  String get clicksPerDay => isAr ? 'النقرات حسب اليوم' : 'Clics par jour';
  String get topClicked => isAr ? 'المنتجات الأكثر نقراً' : 'Produits les plus cliqués';
  String get emptyStats => isAr
      ? 'شارك رابطك لترى نقراتك الأولى'
      : 'Partage ton lien pour voir tes premiers clics';
  String get copyLink => isAr ? 'نسخ الرابط' : 'Copier le lien';
  String get copied => isAr ? 'تم النسخ' : 'Lien copié';

  String get changePhoto => isAr ? 'تغيير الصورة' : 'Changer la photo';
  String get displayName => isAr ? 'الاسم الظاهر' : 'Nom affiché';
  String get bio => isAr ? 'نبذة' : 'Bio';
  String get myShopLink => isAr ? 'رابط متجري' : 'Lien de ma boutique';
  String get socials => isAr ? 'الشبكات الاجتماعية' : 'Réseaux sociaux';
  String get shopLanguage => isAr ? 'لغة متجري' : 'Langue de ma boutique';
  String get payout => isAr ? 'تحويل العمولات' : 'Versement des commissions';
  String get payoutHint =>
      isAr ? 'يُحدَّد لاحقاً (تحويل، D17…)' : 'À définir (virement, D17…)';
  String get notifications => isAr ? 'إشعارات' : 'Notifications';
  String get help => isAr ? 'مساعدة' : 'Aide';
  String get logout => isAr ? 'تسجيل الخروج' : 'Se déconnecter';
  String get deleteAccount => isAr ? 'حذف حسابي' : 'Supprimer mon compte';
  String get deleteConfirm => isAr
      ? 'سيُحذف حسابك وبيانات متجرك من فلوكة. هذا الإجراء نهائي.'
      : 'Ton compte et ta boutique seront supprimés de Flouka. Cette action est définitive.';
  String get deleteNow => isAr ? 'حذف نهائياً' : 'SUPPRIMER DÉFINITIVEMENT';
  String get cancel => isAr ? 'إلغاء' : 'Annuler';
  String get deleted => isAr ? 'تم حذف الحساب' : 'Compte supprimé';

  String get brandOnboard => isAr ? 'إنشاء متجر العلامة' : 'Créer ma boutique marque';
  String get stepInfo => isAr ? 'بيانات' : 'Infos';
  String get stepSite => isAr ? 'الموقع والكتالوج' : 'Site et catalogue';
  String get stepRate => isAr ? 'العمولة' : 'Commission';
  String get stepReview => isAr ? 'التحقق' : 'Validation';
  String get commissionRate => isAr ? 'نسبة العمولة' : 'Taux de commission';
  String get commissionHelp => isAr
      ? 'ما تدفعه لصانع المحتوى عن بيعة جلبها إليك.'
      : 'Ce que tu verses au créateur sur une vente qu’il t’a apportée.';
  String get commissionExample => isAr
      ? 'عن كل 100 د.ت تُباع بفضل صانع محتوى، يحصل على 10 د.ت.'
      : 'Pour 100 DT vendus grâce à un créateur, il touche 10 DT.';
  String get howSales => isAr ? 'كيف تُصرَّح المبيعات؟' : 'Comment déclarez-vous les ventes ?';
  String get attrWindow => isAr ? 'مدة الإسناد بعد النقرة' : 'Durée d’attribution après le clic';
  String get previous => isAr ? 'الخطوة السابقة' : 'Étape précédente';
  String get declareSales => isAr ? 'تصريح مبيعات الشهر' : 'DÉCLARER LES VENTES DU MOIS';
  String get clicksToSite => isAr ? 'نقرات نحو موقعك' : 'Clics vers ton site';
  String get activeCreators => isAr ? 'صنّاع نشطون' : 'Créateurs actifs';
  String get liveProducts => isAr ? 'منتجات منشورة' : 'Produits en ligne';
  String get commissionsDue => isAr ? 'عمولات مستحقة' : 'Commissions dues';
  String get topCreators => isAr ? 'من يجلب لك الأكثر' : 'Créateurs qui t’apportent le plus';
  String get validatedShop => isAr ? 'متجر موثَّق' : 'Boutique validée';

  String get consentTitle => isAr ? 'القياس والخصوصية' : 'Mesure et confidentialité';
  String get consentBody => isAr
      ? 'قبل تفعيل أي أداة قياس (Clarity، PostHog في الاتحاد الأوروبي، Firebase/GA4)، نطلب موافقتك. التطبيق يعمل بدونها. لا سلّة فلوكة ولا شراء داخل التطبيق: النقرة تفتح موقع العلامة.'
      : 'Avant d’activer un outil de mesure (Clarity, PostHog UE, Firebase/GA4), nous demandons ton accord. L’app fonctionne sans. Pas de panier Flouka ni d’achat in-app : le clic ouvre le site de la marque.';
  String get consentAccept => isAr ? 'أوافق على القياس' : 'J’ACCEPTE LA MESURE';
  String get consentRefuse => isAr ? 'متابعة بدون قياس' : 'CONTINUER SANS MESURE';
  String get privacy => isAr ? 'سياسة الخصوصية' : 'Politique de confidentialité';
  String get terms => isAr ? 'شروط الاستخدام' : 'Conditions d’usage';
  String get howItWorks => isAr ? 'كيف يعمل' : 'Comment ça marche';
  String get cookies => isAr ? 'ملفات الارتباط' : 'Cookies';
  String get partnership => isAr ? 'شراكة' : 'Partenariat';

  String get leavingFlouka => isAr ? 'مغادرة فلوكة' : 'Tu quittes Flouka';
  String get leavingBody => isAr
      ? 'ستُفتح صفحة العلامة في المتصفح. فلوكة لا تستلم الدفع.'
      : 'Le site de la marque s’ouvre dans le navigateur. Flouka n’encaisse pas.';
  String get openSite => isAr ? 'فتح الموقع' : 'OUVRIR LE SITE';
  String get handleUnknown => isAr ? 'هذا الرابط غير موجود' : 'Cette page n’existe pas';
  String get goHome => isAr ? 'العودة إلى الرئيسية' : 'Retour à l’accueil';
  String get demoContent => isAr ? 'محتوى تجريبي' : 'CONTENU FICTIF';
  String get favorites => isAr ? 'المفضلة' : 'Favoris';
  String get gifts => isAr ? 'للهدية' : 'À offrir';
  String get settings => isAr ? 'الإعدادات' : 'Réglages';
  String get account => isAr ? 'الحساب' : 'Compte';


  // ---- Live API (texts shared with the website) -------------------------------
  String _t(String fr, String ar) => isAr ? ar : fr;

  String get loadError => _t('Impossible de charger pour le moment.', 'تعذّر التحميل حالياً.');
  String get retry => _t('RÉESSAYER', 'حاول مرة أخرى');

  // Home categories
  String get shopBy => _t('Shopper par', 'تسوّق حسب');
  String get categoryTitle => _t('Catégorie', 'الفئة');
  String get categoryText => _t('Le meilleur de chaque univers, choisi avec soin.', 'الأفضل في كل عالم، باختيار دقيق.');
  String get shopKicker => _t('Shopper', 'تسوّق');
  String get comingSoon => _t('Bientôt', 'قريبًا');
  String get brandsTitle => _t('Marques', 'العلامات');

  // Sign-in
  String get loginHintNoPassword =>
      _t('Sans mot de passe : Google, Apple ou un code reçu par e-mail.', 'بدون كلمة سرّ: Google أو Apple أو رمز يصلك على بريدك.');
  String get emailLabel => _t('E-mail', 'البريد الإلكتروني');
  String get sendEmailCode => _t('RECEVOIR UN CODE PAR E-MAIL', 'استلام رمز على البريد');
  String get codeSentTo => _t('Code à 6 chiffres envoyé à', 'أرسلنا رمزاً من 6 أرقام إلى');
  String get codeExpiry =>
      _t('Valable 10 minutes. Rien reçu ? Regarde dans les spams.', 'صالح لمدة 10 دقائق. لم يصلك؟ تحقّق من الرسائل غير المرغوب فيها.');
  String get changeEmail => _t("Changer d'e-mail", 'تغيير البريد');
  String get resendCode => _t('Renvoyer le code', 'إعادة إرسال الرمز');
  String get emailInvalid => _t('Adresse e-mail invalide', 'بريد إلكتروني غير صالح');
  String get wrongCode => _t('Code incorrect', 'رمز غير صحيح');
  String get otpSendFailed => _t("Échec de l'envoi du code", 'فشل إرسال الرمز');
  String get googleLoginFailed => _t('Échec de la connexion Google', 'فشل تسجيل الدخول عبر Google');
  String get appleLoginFailed => _t('Échec de la connexion Apple', 'فشل تسجيل الدخول عبر Apple');
  String get authUnavailable =>
      _t('Connexion indisponible pour le moment, réessaie dans un instant.', 'الدخول غير متاح حالياً، حاول بعد قليل.');
  String get loginRequired => _t('Connexion requise', 'يلزم تسجيل الدخول');
  String get signInCta => _t('SE CONNECTER', 'تسجيل الدخول');

  // Product and brand
  String get linkUnavailable => _t('Lien indisponible', 'الرابط غير متاح');
  String get promoCode => _t('Code promo', 'كود التخفيض');
  String get codesPromo => _t('Codes promo', 'أكواد الخصم');
  String get promoHint => _t('À saisir au paiement sur le site de la marque.', 'استعمله عند الدفع على موقع العلامة.');

  // Creator space (creator-space-i18n on the web)
  String get applyKicker => _t('Créer', 'أنشئ');
  String get applyTitle => _t('Ta boutique,', 'متجرك،');
  String get applyTitleEm => _t('en 30 secondes', 'في 30 ثانية');
  String get handleLabel => _t('Identifiant', 'المعرّف');
  String get handleHelp => _t('/shop/ton.identifiant', '‎/shop/identifiant');
  String get handleAvailable => _t('Disponible.', 'متاح.');
  String get handleTaken => _t('Déjà pris.', 'مستخدم.');
  String get handleInvalid => _t('Lettres, chiffres, point ou tiret. 2 à 40.', 'أحرف أو أرقام أو نقطة. 2 إلى 40.');
  String get socialLabel => _t('Instagram ou TikTok', 'إنستغرام أو تيك توك');
  String get socialHelp => _t('Lien ou @.', 'رابط أو @.');
  String get socialInstagram => _t('Instagram', 'إنستغرام');
  String get socialTiktok => _t('TikTok', 'تيك توك');
  String get socialRequired => _t('Ajoute Instagram ou TikTok.', 'أضف إنستغرام أو تيك توك.');
  String get socialInvalid => _t('Identifiant invalide.', 'معرّف غير صالح.');
  String get applyCta => _t('CRÉER MA BOUTIQUE', 'أنشئ متجري');
  String get applySending => _t('Création…', 'جارٍ الإنشاء…');
  String get tryAgain => _t('Réessaie.', 'حاول مرة أخرى.');
  String get pendingTitle => _t('En revue', 'قيد المراجعة');
  String get pendingText => _t('On vérifie ta boutique.', 'نراجع متجرك.');
  String get blockedText =>
      _t('Boutique refusée ou suspendue. Contacte le support.', 'المتجر مرفوض أو موقوف. تواصل مع الدعم.');
  String get firstProducts => _t('Ajoute tes premiers produits', 'أضف منتجاتك الأولى');
  String get emptySelection => _t('Pas encore de produit.', 'لا يوجد منتج بعد.');
  String get remove => _t('Retirer', 'إزالة');
  String get moveUp => _t('Monter', 'إلى الأعلى');
  String get moveDown => _t('Descendre', 'إلى الأسفل');
  String get pickPending => _t('En attente de la marque', 'في انتظار العلامة');
  String get pickApproved => _t('Validé par la marque', 'معتمد من العلامة');
  String get pickRejected => _t('Refusé par la marque : retiré de votre page', 'رفضته العلامة: أزيل من صفحتك');
  String get days7 => _t('7 jours', '7 أيام');
  String get days30 => _t('30 jours', '30 يوماً');
  String get days90 => _t('90 jours', '90 يوماً');
  String get visits => _t('Visites', 'الزيارات');
  String get ordersLabel => _t('Commandes', 'الطلبات');
  String get earnedLabel => _t('Acquis', 'مكتسب');
  String get pendingMoney => _t('En attente', 'قيد الانتظار');
  String get topProducts => _t('Produits les plus visités', 'أكثر المنتجات زيارة');
  String get noClicks => _t('Pas encore de visite. Partagez un lien de votre sélection pour commencer.',
      'لا توجد زيارات بعد. شارك رابطاً من اختياراتك للبدء.');
  String get changePhotoHint => _t('JPG, PNG ou WebP, 5 Mo maximum.', 'JPG أو PNG أو WebP، بحد أقصى 5 ميغابايت.');
  String get changePhotoSize => _t('La photo doit faire moins de 5 Mo.', 'يجب أن يكون حجم الصورة أقل من 5 ميغابايت.');
  String get changePhotoError => _t("La photo n'a pas pu être enregistrée.", 'تعذر حفظ الصورة.');

  // Paste a product link
  String get pasteKicker => _t('Un lien, un produit', 'رابط واحد، منتج واحد');
  String get pasteTitle => _t("Colle le lien d'un produit", 'الصق رابط منتج');
  String get pasteHelp => _t(
      'Ouvre le produit sur le site de la marque, copie son adresse, colle-la ici. On crée ton lien suivi.',
      'افتح المنتج على موقع العلامة، انسخ عنوانه والصقه هنا. ننشئ لك رابطك المتتبَّع.');
  String get pasteLabel => _t('Lien du produit', 'رابط المنتج');
  String get pasteButton => _t('CRÉER MON LIEN', 'أنشئ رابطي');
  String get pasteReading => _t('Lecture de la page…', 'جارٍ قراءة الصفحة…');
  String get pasteInvalid =>
      _t("Ce lien n'est pas valide. Colle l'adresse complète du produit.", 'هذا الرابط غير صالح. الصق العنوان الكامل للمنتج.');
  String get pasteNotPartner => _t("Cette marque n'est pas encore sur Flouka.", 'هذه العلامة ليست على فلوكا بعد.');
  String get pasteNotProduct => _t(
      'Ce lien ne mène pas à une fiche produit. Ouvre le produit chez la marque, puis copie son adresse.',
      'هذا الرابط لا يقود إلى صفحة منتج. افتح المنتج على موقع العلامة ثم انسخ عنوانه.');
  String get pasteFetchFailed => _t("On n'arrive pas à lire cette page pour l'instant. Réessaie dans un instant.",
      'لا يمكن قراءة هذه الصفحة الآن. حاول مرة أخرى بعد قليل.');
  String get pasteLimit => _t("Tu as atteint la limite de produits créés par lien aujourd'hui. Réessaie demain.",
      'وصلت إلى حد المنتجات المنشأة من الروابط اليوم. حاول غداً.');
  String get pasteExpired => _t("L'aperçu a expiré. Colle de nouveau le lien.", 'انتهت صلاحية المعاينة. الصق الرابط من جديد.');
  String get pasteRejected => _t('La marque a refusé ce produit pour ta boutique.', 'رفضت العلامة هذا المنتج لمتجرك.');
  String get pasteFull => _t('Ta sélection est pleine.', 'قائمتك ممتلئة.');
  String get pasteGeneric => _t('Une erreur est survenue. Réessaie.', 'حدث خطأ. حاول مرة أخرى.');
  String get pasteTooMany => _t("Trop d'essais. Attends une minute.", 'محاولات كثيرة. انتظر دقيقة.');
  String get pastePreviewTitle => _t('Vérifie ton produit', 'تحقق من منتجك');
  String get pasteNoPrice => _t('Prix chez la marque', 'السعر عند العلامة');
  String get pasteNameLabel => _t('Nom du produit', 'اسم المنتج');
  String get pasteNameLocked => _t('Ce produit est déjà dans le catalogue Flouka.', 'هذا المنتج موجود في كتالوج فلوكا.');
  String get pastePhotoChange => _t('Changer la photo', 'تغيير الصورة');
  String get pasteInstant =>
      _t("Ton lien est actif tout de suite. La marque n'a rien à valider.", 'رابطك يعمل فوراً. لا شيء ينتظر موافقة العلامة.');
  String get pasteAlready => _t('Ce produit est déjà dans ta boutique.', 'هذا المنتج موجود في متجرك.');
  String get pasteConfirm => _t('AJOUTER À MA BOUTIQUE', 'أضِف إلى متجري');
  String get pasteAdding => _t('Ajout…', 'جارٍ الإضافة…');
  String get pasteReadyTitle => _t('Ton lien est prêt', 'رابطك جاهز');
  String get pasteReadyShop => _t('Le produit est dans ta boutique.', 'المنتج في متجرك.');
  String get pasteReadyPending =>
      _t('Ton lien marchera dès que ta boutique sera validée.', 'سيعمل رابطك فور قبول متجرك.');
  String get pasteYourLink => _t('Ton lien suivi', 'رابطك المتتبَّع');
  String get pasteAnother => _t('Coller un autre lien', 'الصق رابطاً آخر');
  String get pasteDone => _t('Terminé', 'تم');


  // ---- Brand space (vendor-brand-i18n and collab-i18n on the web) ---------------
  String get bIntro => _t('Gérez votre boutique et vos produits. Chaque produit renvoie vers votre site, avec un lien suivi.',
      'أدر متجرك ومنتجاتك. كل منتج يوجّه إلى موقعك عبر رابط متتبَّع.');
  String get bTabShop => _t('Boutique', 'المتجر');
  String get bTabProducts => _t('Produits', 'المنتجات');
  String get bTabCreators => _t('Créateurs', 'صناع المحتوى');
  String get bPhone => _t('Téléphone', 'الهاتف');
  String get bPassword => _t('Mot de passe', 'كلمة المرور');
  String get bSignIn => _t('SE CONNECTER', 'تسجيل الدخول');
  String get bSignOut => _t('Se déconnecter', 'تسجيل الخروج');
  String get bSignInFailed => _t('Téléphone ou mot de passe incorrect.', 'الهاتف أو كلمة المرور غير صحيحة.');
  String get bNoAccount => _t('Pas encore de compte ?', 'ليس لديك حساب بعد؟');
  String get bCreateBrandAccount => _t('Créer un compte marque', 'إنشاء حساب علامة');
  String get bHaveAccount => _t('Déjà un compte ?', 'لديك حساب؟');
  String get bCodeLogin => _t('Se connecter avec un code par e-mail', 'الدخول برمز عبر البريد الإلكتروني');
  String get bRegisterIntro => _t('Gratuit. Votre marque apparaît sur Flouka après une vérification par notre équipe.',
      'مجاني. تظهر علامتك على Flouka بعد مراجعة فريقنا.');
  String get bBrandName => _t('Nom de la marque', 'اسم العلامة');
  String get bEmail => _t('E-mail (pour recevoir vos codes de connexion)', 'البريد الإلكتروني (لاستلام رموز الدخول)');
  String get bWebsite => _t('Site web de la marque', 'موقع العلامة');
  String get bWebsiteHelp => _t('Vos produits renverront vers ce site. Adresse en http:// ou https://.',
      'ستوجّه منتجاتك إلى هذا الموقع. عنوان يبدأ بـ http:// أو https://.');
  String get bPasswordHelp => _t('8 caractères minimum.', '8 أحرف على الأقل.');
  String get bPasswordConfirm => _t('Confirmer le mot de passe', 'تأكيد كلمة المرور');
  String get bPasswordMismatch => _t('Les deux mots de passe ne correspondent pas.', 'كلمتا المرور غير متطابقتين.');
  String get bPasswordShort => _t('Le mot de passe doit contenir au moins 8 caractères.', 'يجب أن تحتوي كلمة المرور على 8 أحرف على الأقل.');
  String get bCreateAccount => _t('CRÉER MON COMPTE', 'إنشاء حسابي');
  String get bAccountBlocked => _t("Ce compte est bloqué. Contactez l'équipe Flouka.", 'هذا الحساب محظور. تواصل مع فريق Flouka.');
  String get bPendingReview => _t(
      "Votre marque est en cours de validation par l'équipe Flouka : elle n'est pas encore visible sur le site.",
      'علامتك قيد المراجعة من فريق Flouka: ليست ظاهرة على الموقع بعد.');
  String get bCodeTitle => _t('Connexion par e-mail', 'الدخول عبر البريد الإلكتروني');
  String get bSendCode => _t('RECEVOIR UN CODE PAR E-MAIL', 'استلام رمز عبر البريد الإلكتروني');
  String get bCode => _t('Code à 6 chiffres reçu par e-mail', 'الرمز المكوّن من 6 أرقام المستلم عبر البريد');
  String get bValidate => _t('VALIDER', 'تأكيد');
  String get bMailUnavailable => _t(
      "L'envoi d'e-mails n'est pas encore activé. Connectez-vous avec votre mot de passe ou contactez l'équipe Flouka.",
      'إرسال البريد الإلكتروني غير مفعّل بعد. ادخل بكلمة المرور أو تواصل مع فريق Flouka.');
  String get bBackToSignIn => _t('Retour à la connexion', 'العودة إلى تسجيل الدخول');
  String get bShopName => _t('Nom de la boutique', 'اسم المتجر');
  String get bDescription => _t('Description', 'الوصف');
  String get bLogo => _t('Logo', 'الشعار');
  String get bCover => _t('Image de couverture', 'صورة الغلاف');
  String get bChooseImage => _t('Choisir une image', 'اختيار صورة');
  String get bSave => _t('ENREGISTRER', 'حفظ');
  String get bSaved => _t('Enregistré.', 'تم الحفظ.');
  String get bInvalidUrl => _t('Lien invalide : utilisez une adresse qui commence par http:// ou https://.',
      'رابط غير صالح: استعمل عنوانا يبدأ بـ http:// أو https://.');
  String get bImageHelp => _t('JPG, PNG ou WebP, 5 Mo maximum.', 'JPG أو PNG أو WebP، 5 ميغابايت كحد أقصى.');
  String get bProductsEmpty => _t("Aucun produit pour l'instant. Ajoutez votre premier produit.", 'لا توجد منتجات بعد. أضف منتجك الأول.');
  String get bAddProduct => _t('AJOUTER UN PRODUIT', 'إضافة منتج');
  String get bEditProduct => _t('Modifier le produit', 'تعديل المنتج');
  String get bProductTitle => _t('Nom du produit', 'اسم المنتج');
  String get bPrice => _t('Prix (DT)', 'السعر (د.ت)');
  String get bCategory => _t('Catégorie', 'الفئة');
  String get bChoose => _t('Choisir…', 'اختر…');
  String get bProductLink => _t('Lien du produit sur votre site', 'رابط المنتج على موقعك');
  String get bProductLinkHelp => _t('Les clients qui touchent ce produit sur Flouka arrivent sur cette page.',
      'الزبائن الذين يلمسون هذا المنتج على Flouka يصلون إلى هذه الصفحة.');
  String get bProductImage => _t('Photo du produit', 'صورة المنتج');
  String get bImageRequired => _t('Ajoutez une photo du produit.', 'أضف صورة للمنتج.');
  String get bEdit => _t('Modifier', 'تعديل');
  String get bDelete => _t('Supprimer', 'حذف');
  String get bConfirmDelete => _t('Supprimer ce produit ?', 'حذف هذا المنتج؟');
  String get bNoLink => _t('Sans lien : le site de la boutique est utilisé.', 'بدون رابط: يُستعمل موقع المتجر.');
  String get bError => _t('Une erreur est survenue. Réessayez.', 'حدث خطأ. أعد المحاولة.');
  String get bCreatorsIntro => _t('Les créateurs qui recommandent vos produits.', 'صناع المحتوى الذين يوصون بمنتجاتك.');
  String get bAutoApprove => _t('Valider automatiquement tous les créateurs', 'قبول جميع صناع المحتوى تلقائيًا');
  String get bDefaultRate => _t('Commission par défaut (%)', 'العمولة الافتراضية (%)');
  String get bNoRequests => _t('Aucune demande.', 'لا توجد طلبات.');
  String get bApprove => _t('Valider', 'قبول');
  String get bReject => _t('Refuser', 'رفض');
  String get bStatusPending => _t('En attente', 'قيد الانتظار');
  String get bStatusApproved => _t('Validé', 'مقبول');
  String get bStatusRejected => _t('Refusé', 'مرفوض');
}
