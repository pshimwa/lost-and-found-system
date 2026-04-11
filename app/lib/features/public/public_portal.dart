import 'package:app/core/auth/auth_controller.dart';
import 'package:app/core/constants/app_colors.dart';
import 'package:app/core/constants/rwanda_locations.dart';
import 'package:app/core/network/api_service.dart';
import 'package:app/core/utils/photo_url.dart';
import 'package:app/features/public/chat_screen.dart';
import 'package:app/features/public/client_auth_screen.dart';
import 'package:app/shared/utils/document_input_validation.dart';
import 'package:dio/dio.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

// ─── Language Strings ────────────────────────────────────────────────────────

const _kStrings = {
  'English (EN)': {
    'title': 'Lost & Found System – Rwanda',
    'welcome': "Welcome to Rwanda's Lost & Found System",
    'subtitle': 'Find your lost items and claim them securely.',
    'allSearch': 'All',
    'docSearch': 'Document',
    'generalSearch': 'General Item',
    'searchHintAll':
        'Search by reference, document number, or item description...',
    'searchHintDoc': 'Enter National ID, Passport, or Reference Code...',
    'searchHintGeneral':
        'Describe the item, e.g. "blue wallet", "Samsung phone"...',
    'searchBtn': 'Search',
    'districtLbl': 'District',
    'sectorLbl': 'Sector',
    'allDistricts': 'All Districts',
    'allSectors': 'All Sectors',
    'itemTypeLbl': 'Item Type',
    'allTypes': 'All Types',
    'statusLbl': 'Status',
    'allStatuses': 'All Statuses',
    'foundItem': 'Have you found an item?',
    'submitHere': 'Submit it here',
    'foundItemSuffix': ' to help locate the owner.',
    'recentTitle': 'Recent Lost & Found Items',
    'showing': 'Showing',
    'of': 'of',
    'results': 'results.',
    'viewMoreItems': 'View More Items',
    'viewDetails': 'View Details',
    'howItWorks': 'How It Works',
    'step1': 'Search for your lost item',
    'step2': 'Submit a claim with OTP verification',
    'step3': 'Collect your item with verification',
    'faqTitle': 'Frequently Asked Questions',
    'faq1Q': 'How do I claim a lost item?',
    'faq2Q': 'What items can be claimed?',
    'faq3Q': 'How long are items held?',
    'faq1A':
        'Search for your item using your document number or reference code. Once found, click "View Details" and submit a claim. You will receive an OTP on your phone to verify your identity. After verification, your claim is reviewed and you can collect the item from the designated pickup point.',
    'faq2A':
        'Any item found and registered by staff can be claimed. This includes sensitive documents and general items. All items require identity verification before release.',
    'faq3A':
        'Items are held at the designated pickup office for up to 90 days. If they remain unclaimed after that period, the case is archived under national policy.',
    'secureTitle': 'Secure & Easy Claim Process',
    'secureBody':
        'Verify your claim with a one-time password (OTP) to ensure your lost item is released safely to you. Secure & always safe.',
    'submitClaim': 'Submit Claim',
    'foundTitle': 'Found an Item?',
    'foundBody':
        'If you have found a lost item, please hand it in to the nearest sector office or police post in the area where it was found.\n\nStaff members will log it into the system and the automated matching engine will try to notify the owner.',
    'understood': 'Understood',
    'noResults': 'No items found. Try adjusting your search or filters.',
    'loadMore': 'Load More Items',
    'foundIn': 'Found in',
    'district': 'District',
    'sector': 'Sector',
    'found': 'Found',
    'ref': 'Ref',
    'claimDialog_title': 'Case Details',
    'claimDialog_subtitle': 'Reference',
    'claimDialog_cta': 'Claim this Item',
    'claimForm_title': 'Submit Your Claim',
    'claimForm_hint':
        'Fill in your details. An OTP will be sent to verify your identity.',
    'claimForm_hint_general':
        'Fill in your details and describe the item clearly. Staff will review your claim in person before release.',
    'claimForm_name': 'Full Name',
    'claimForm_phone': 'Phone Number (+250...)',
    'claimForm_doc': 'Document Number (optional)',
    'claimForm_proof': 'Ownership proof (color, brand, unique marks, contents)',
    'claimForm_submit': 'Submit & Send OTP',
    'otpTitle': 'OTP Verification',
    'otpHint': 'An OTP has been sent to your phone. Enter it below.',
    'otpField': '6-digit OTP code',
    'otpVerify': 'Verify OTP',
    'successTitle': 'Claim Verified!',
    'successBody':
        'Your claim has been verified. Please collect your item from:',
    'reviewTitle': 'Claim Under Review',
    'reviewBody':
        'Your claim was received, but this item now has multiple claimants. The case has been escalated for manual review.',
    'reviewNote':
        'Staff or Admin/Supervisor will review the competing claims before any item is released.',
    'pickupNote':
        'Bring a valid ID and your reference code to the pickup point.',
    'verifyTitle': 'Final Verification Required',
    'verifyBody':
        'Your phone number has been verified, but the item will only be released after staff confirm the ownership details in person.',
    'verifyNote':
        'Visit the sector office with proof that helps identify the item. Release is not guaranteed until final verification is completed.',
    'nextStep': 'Next Step',
    'done': 'Done',
    'back': 'Back',
    'debugOtp': 'Debug OTP',
    'loginLink': 'Login',
    'signIn': 'Sign In',
    'myAccount': 'My Dashboard',
    'signOut': 'Sign Out',
    'provinceLbl': 'Province',
    'allProvinces': 'All Provinces',
    'contactFinder': 'Contact Finder via Chat',
    'postFoundItemBtn': 'Post a Found Item',
    'foundSensitiveTitle': 'Sensitive Items',
    'foundSensitiveBody': 'National ID, Passport, Bank Card, Driving Licence, Student Card\n\nPlease bring to the nearest district office or police station. Staff will register them in the system.',
    'foundNonSensitiveTitle': 'Non-Sensitive Items',
    'foundNonSensitiveBody': 'Phone, wallet, bag, glasses, keys, and other general items\n\nYou can keep it and post it on this portal. The owner can find and contact you via our secure in-app chat to arrange a handover meeting.',
    'foundAtMeta': 'Found At',
    'submittedMeta': 'Submitted',
    'descriptionMeta': 'Description',
    'itemTypeMeta': 'Item Type',
    'documentMeta': 'Document',
    'itemMeta': 'Item',
    'typeMeta': 'Type',
    'locationMeta': 'Location',
    'submittedToMeta': 'Submitted To',
    'statusMeta': 'Status',
    'foundMeta': 'Found',
    'tapToEnlarge': 'Tap to enlarge',
    'claimForm_sensitiveHint':
        'Enter the document details that only the true owner should know.',
  },
  'Français (FR)': {
    'title': 'Système d\'Objets Trouvés – Rwanda',
    'welcome': 'Bienvenue dans le Système Objets Trouvés du Rwanda',
    'subtitle': 'Trouvez vos objets perdus et réclamez-les en toute sécurité.',
    'allSearch': 'Tous',
    'docSearch': 'Recherche de Document',
    'generalSearch': 'Recherche Générale',
    'searchHintAll':
        'Recherchez par référence, numéro de document ou description...',
    'searchHintDoc':
        'Entrez le numéro de la carte d\'identité, du passeport ou le code de référence...',
    'searchHintGeneral':
        'Décrivez l\'objet, ex: "portefeuille bleu", "téléphone Samsung"...',
    'searchBtn': 'Rechercher',
    'districtLbl': 'District',
    'sectorLbl': 'Secteur',
    'allDistricts': 'Tous les Districts',
    'allSectors': 'Tous les Secteurs',
    'itemTypeLbl': 'Type d\'objet',
    'allTypes': 'Tous les Types',
    'statusLbl': 'Statut',
    'allStatuses': 'Tous les Statuts',
    'foundItem': 'Avez-vous trouvé un objet?',
    'submitHere': 'Soumettre ici',
    'foundItemSuffix': ' pour aider à retrouver le propriétaire.',
    'recentTitle': 'Objets Perdus et Trouvés Récents',
    'showing': 'Affichage',
    'of': 'de',
    'results': 'résultats.',
    'viewMoreItems': 'Voir Plus d\'Objets',
    'viewDetails': 'Voir Détails',
    'howItWorks': 'Comment Ça Marche',
    'step1': 'Recherchez votre objet perdu',
    'step2': 'Soumettez une réclamation avec vérification OTP',
    'step3': 'Récupérez votre objet avec vérification',
    'faqTitle': 'Questions Fréquentes',
    'faq1Q': 'Comment récupérer un objet perdu?',
    'faq2Q': 'Quels objets peuvent être réclamés?',
    'faq3Q': 'Combien de temps les objets sont-ils conservés?',
    'faq1A':
        'Recherchez votre objet avec votre numéro de document ou votre code de référence. Une fois trouvé, cliquez sur "Voir Détails" et soumettez votre réclamation. Vous recevrez un OTP sur votre téléphone pour vérifier votre identité. Après vérification, votre demande sera examinée et vous pourrez récupérer l’objet au point de retrait indiqué.',
    'faq2A':
        'Tout objet trouvé et enregistré par le personnel peut être réclamé. Cela inclut les documents sensibles ainsi que les objets généraux. Une vérification d’identité est toujours requise avant la remise.',
    'faq3A':
        'Les objets sont conservés au point de retrait désigné pendant 90 jours maximum. Passé ce délai, le dossier est archivé conformément à la politique nationale.',
    'secureTitle': 'Processus de Réclamation Sécurisé',
    'secureBody':
        'Vérifiez votre réclamation avec un mot de passe à usage unique (OTP) pour vous assurer que votre objet est restitué en toute sécurité.',
    'submitClaim': 'Soumettre la Réclamation',
    'foundTitle': 'Objet Trouvé?',
    'foundBody':
        'Si vous avez trouvé un objet, veuillez le déposer au bureau de secteur le plus proche ou au poste de police de la zone où il a été trouvé.\n\nLe personnel l\'enregistrera et le système notifiera automatiquement le propriétaire.',
    'understood': 'Compris',
    'noResults': 'Aucun objet trouvé. Essayez d\'ajuster votre recherche.',
    'loadMore': 'Charger Plus',
    'foundIn': 'Trouvé à',
    'district': 'District',
    'sector': 'Secteur',
    'found': 'Trouvé',
    'ref': 'Réf',
    'claimDialog_title': 'Détails du Dossier',
    'claimDialog_subtitle': 'Référence',
    'claimDialog_cta': 'Réclamer cet Objet',
    'claimForm_title': 'Soumettre votre Réclamation',
    'claimForm_hint': 'Un OTP sera envoyé pour vérifier votre identité.',
    'claimForm_hint_general':
        'Remplissez vos informations et décrivez clairement l’objet. Le personnel vérifiera votre réclamation en personne avant toute remise.',
    'claimForm_name': 'Nom Complet',
    'claimForm_phone': 'Numéro de Téléphone (+250...)',
    'claimForm_doc': 'Numéro du document (optionnel)',
    'claimForm_proof': 'Preuve de propriété (couleur, marque, contenu)',
    'claimForm_submit': 'Soumettre & Envoyer OTP',
    'otpTitle': 'Vérification OTP',
    'otpHint': 'Un OTP a été envoyé sur votre téléphone.',
    'otpField': 'Code OTP à 6 chiffres',
    'otpVerify': 'Vérifier OTP',
    'successTitle': 'Réclamation Vérifiée!',
    'successBody':
        'Votre réclamation a été vérifiée. Récupérez votre objet auprès de:',
    'reviewTitle': 'Réclamation en Cours de Vérification',
    'reviewBody':
        'Votre réclamation a été reçue, mais cet objet a maintenant plusieurs demandeurs. Le dossier a été transmis pour examen manuel.',
    'reviewNote':
        'Le personnel ou l’administrateur/superviseur examinera les réclamations concurrentes avant toute remise.',
    'pickupNote':
        'Apportez une pièce d\'identité valide et votre code de référence.',
    'verifyTitle': 'Vérification finale requise',
    'verifyBody':
        'Votre numéro de téléphone a été vérifié, mais l\'objet ne sera remis qu\'après confirmation en personne par le personnel.',
    'verifyNote':
        'Présentez-vous au bureau du secteur avec toute preuve utile. La remise n\'est pas garantie avant la vérification finale.',
    'nextStep': 'Étape Suivante',
    'done': 'Terminé',
    'back': 'Retour',
    'debugOtp': 'OTP de débogage',
    'loginLink': 'Login',
    'signIn': 'Connexion',
    'myAccount': 'Mon Tableau de Bord',
    'signOut': 'Déconnexion',
    'provinceLbl': 'Province',
    'allProvinces': 'Toutes les Provinces',
    'contactFinder': 'Contacter via Chat',
    'postFoundItemBtn': 'Publier un Objet Trouvé',
    'foundSensitiveTitle': 'Objets Sensibles',
    'foundSensitiveBody': 'Carte Nationale, Passeport, Carte Bancaire, Permis de Conduire, Carte Étudiante\n\nVeuillez les déposer au bureau de district le plus proche ou au poste de police. Le personnel les enregistrera dans le système.',
    'foundNonSensitiveTitle': 'Objets Non Sensibles',
    'foundNonSensitiveBody': 'Téléphone, portefeuille, sac, lunettes, clés, etc.\n\nVous pouvez le garder et le publier sur ce portail. Le propriétaire pourra vous contacter via notre chat sécurisé pour organiser la remise.',
    'foundAtMeta': 'Trouve a',
    'submittedMeta': 'Depose',
    'descriptionMeta': 'Description',
    'itemTypeMeta': 'Type d\'objet',
    'documentMeta': 'Document',
    'itemMeta': 'Objet',
    'typeMeta': 'Type',
    'locationMeta': 'Lieu',
    'submittedToMeta': 'Depose a',
    'statusMeta': 'Statut',
    'foundMeta': 'Trouve',
    'tapToEnlarge': 'Appuyez pour agrandir',
    'claimForm_sensitiveHint':
        'Entrez les details du document que seul le vrai proprietaire devrait connaitre.',
  },
  'Kinyarwanda (RW)': {
    'title': 'Sisitemu yo Gushakisha Ibintu Byaguhungiye – Rwanda',
    'welcome': 'Murakaza Neza kuri Sisitemu yo Gushakisha Ibintu Byaguhungiye',
    'subtitle': 'Shaka ibintu byaguhungiye kandi ubisabe neza.',
    'allSearch': 'Byose',
    'docSearch': 'Gushakisha Inyandiko',
    'generalSearch': 'Gushakisha Ibintu Byose',
    'searchHintAll':
        'Shakisha ukoresheje reference, nimero y\'inyandiko cyangwa ibisobanuro...',
    'searchHintDoc':
        'Injiza nimero ya Indangamuntu, Pasiporo cyangwa kode yo gukurikira...',
    'searchHintGeneral':
        'Sobanura igikoresho, urugero "umufuko w\'ibara ry\'ikiburu"...',
    'searchBtn': 'Shakisha',
    'districtLbl': 'Akarere',
    'sectorLbl': 'Umurenge',
    'allDistricts': 'Akarere Kose',
    'allSectors': 'Imirenge Yose',
    'itemTypeLbl': 'Ubwoko bw\'Igikoresho',
    'allTypes': 'Ubwoko Bwose',
    'statusLbl': 'Imiterere',
    'allStatuses': 'Imiterere Yose',
    'foundItem': 'Wabonanye ikintu?',
    'submitHere': 'Tanga inyandiko hano',
    'foundItemSuffix': ' kugira ngo tugire inkunga mubibuza nyir\'ibintu.',
    'recentTitle': 'Ibintu Byaguhungiye Biherutse Kuboneka',
    'showing': 'Bigaragara',
    'of': 'mu',
    'results': 'ibisubizo.',
    'viewMoreItems': 'Reba Ibintu Byinshi',
    'viewDetails': 'Reba Amakuru',
    'howItWorks': 'Uburyo Bikora',
    'step1': 'Shakisha igikoresho cyaguhungiye',
    'step2': 'Tanga ikibazo ukoresheje OTP',
    'step3': 'Akira igikoresho cyawe',
    'faqTitle': 'Ibibazo Bikunze Kubazwa',
    'faq1Q': 'Nite nasaba igikoresho cyaguhungiye?',
    'faq2Q': 'Ni ibiki bishobora gusobanurwa?',
    'faq3Q': 'Ibintu bibarizwa igihe kingana iki?',
    'faq1A':
        'Shakisha igikoresho cyawe ukoresheje nimero y\'inyandiko cyangwa kode ya referanse. Iyo ukibonye, kanda kuri "Reba Amakuru" hanyuma utange ubusabe. Urahabwa OTP kuri telefoni yawe kugira ngo wemeze umwirondoro wawe. Nyuma y\'ibyo, ubusabe bwawe busuzumwa maze ukazafatira igikoresho ahabugenewe.',
    'faq2A':
        'Ikintu cyose cyabonetse kandi cyanditswe n\'abakozi gishobora gusabwa. Harimo inyandiko zifite umwihariko n\'ibindi bintu bisanzwe. Mbere yo kugihabwa habanza igenzura ry\'umwirondoro.',
    'faq3A':
        'Ibintu bibikwa ku biro byabigenewe mu gihe kitarenze iminsi 90. Iyo bitarasabwe muri icyo gihe, dosiye irabikwa hakurikijwe amabwiriza y\'igihugu.',
    'secureTitle': 'Uburyo Bworoheye kandi Bufite Umutekano',
    'secureBody':
        'Emeza ikibazo cyawe ukoresheje ijambo ry\'inshuro imwe (OTP) kugira ngo igikoresho cyawe gitangwe neza.',
    'submitClaim': 'Tanga Ikibazo',
    'foundTitle': 'Wabonanye Ikintu?',
    'foundBody':
        'Niba wabonanye ikintu cy\'umuntu, cyishyire ku biro by\'umurenge wa hafi cyangwa mu biro by\'Amapolisi.\n\nAbakozi bazakinjiza mu sisitemu kandi nyir\'ibintu azamenyeshwa.',
    'understood': 'Nemeye',
    'noResults': 'Nta kintu cyabonetse. Gezako guhindura ubushakashatsi.',
    'loadMore': 'Reba Ibindi Bintu',
    'foundIn': 'Byabonywe mu',
    'district': 'Akarere',
    'sector': 'Umurenge',
    'found': 'Byabonywe',
    'ref': 'Ref',
    'claimDialog_title': 'Amakuru y\'Ikibazo',
    'claimDialog_subtitle': 'Inomero',
    'claimDialog_cta': 'Saba iki Gikoresho',
    'claimForm_title': 'Tanga Ikibazo Cyawe',
    'claimForm_hint': 'OTP izo tuzakoherereza kugira ngo emeze uburambe bwawe.',
    'claimForm_hint_general':
        'Shyiramo amakuru yawe kandi usobanure neza icyo kintu. Abakozi bazagenzura ubusabe bwawe imbonankubone mbere yo kugitanga.',
    'claimForm_name': 'Amazina Yombi',
    'claimForm_phone': 'Nimero ya Telefoni (+250...)',
    'claimForm_doc': 'Nimero y\'inyandiko (si ngombwa)',
    'claimForm_proof':
        'Ibimenyetso by\'uburambe (ibara, brand, ibiri mu mfuko)',
    'claimForm_submit': 'Tanga & Ohereza OTP',
    'otpTitle': 'Kwemeza OTP',
    'loginLink': 'Login',
    'signIn': 'Injira',
    'myAccount': 'Imbaho Yanjye',
    'signOut': 'Sohoka',
    'provinceLbl': 'Intara',
    'allProvinces': 'Intara Zose',
    'contactFinder': 'Vugana na Wabonanye',
    'postFoundItemBtn': 'Tanga Ikintu Cyabonetse',
    'foundSensitiveTitle': 'Ibintu Bifite Ibanga',
    'foundSensitiveBody': 'Indangamuntu, Pasiporo, Karita ya Banki, Uruhushya rwo Gutwara Imodoka, Karita ya Munyeshuri\n\nBashe bishire ku biro by\'akarere hafi cyangwa mu biro by\'Amapolisi. Abakozi bazabakinjiza mu sisitemu.',
    'foundNonSensitiveTitle': 'Ibintu Bisanzwe',
    'foundNonSensitiveBody': 'Telefoni, umufuko w\'amafaranga, igikebe, amaso y\'inzigo, intwari, n\'ibindi\n\nUrashobora kubibika hanyuma ubatangazire hano. Nyir\'ibintu azabashakisha akavugana na we ukoresheje chat yihariye kugira ngo muhuze.',
    'otpHint': 'OTP yoherejwe kuri telefoni yawe.',
    'otpField': 'Kode ya OTP ari imibare 6',
    'otpVerify': 'Emeza OTP',
    'successTitle': 'Ikibazo Cyemejwe!',
    'successBody': 'Ikibazo cyawe cyemejwe. Kira igikoresho cyawe mu:',
    'reviewTitle': 'Ikibazo Kirimo Gusuzumwa',
    'reviewBody':
        'Ikibazo cyawe cyakiriwe, ariko iki gikoresho gifite abasaba barenze umwe. Dosiye yahise ijyanwa mu isuzuma ryihariye.',
    'reviewNote':
        'Abakozi cyangwa Admin/Supervisor bazabanza gusuzuma ibisabwa byose mbere yo gutanga icyo kintu.',
    'pickupNote': 'Zana indangamuntu ikurikiza n\'inomero yo gukurikira.',
    'verifyTitle': 'Hakenewe igenzura rya nyuma',
    'verifyBody':
        'Telefoni yawe yemejwe, ariko icyo kintu kizatangwa gusa nyuma y\'uko abakozi bagenzuye nyiracyo imbonankubone.',
    'verifyNote':
        'Jya ku biro by\'umurenge uzanye ibimenyetso bifasha kugaragaza ko ari icyawe. Gutanga ntabwo byemezwa mbere y\'igenzura rya nyuma.',
    'nextStep': 'Intambwe Ikurikira',
    'done': 'Birangiye',
    'back': 'Subira Inyuma',
    'debugOtp': 'OTP ya tekiniki',
    'foundAtMeta': 'Byabonywe i',
    'submittedMeta': 'Byakiriwe',
    'descriptionMeta': 'Ibisobanuro',
    'itemTypeMeta': 'Ubwoko bw\'igikoresho',
    'documentMeta': 'Inyandiko',
    'itemMeta': 'Igikoresho',
    'typeMeta': 'Ubwoko',
    'locationMeta': 'Ahantu',
    'submittedToMeta': 'Byatangiwe',
    'statusMeta': 'Imiterere',
    'foundMeta': 'Byabonywe',
    'tapToEnlarge': 'Kanda kugira ngo ubigire binini',
    'claimForm_sensitiveHint':
        'Andika amakuru y\'inyandiko nyirayo nyawe gusa yagombye kumenya.',
  },
};

// ─── Public-facing statuses only ─────────────────────────────────────────────
const List<String> _kPublicStatuses = [
  'UNMATCHED',
  'NOTIFIED',
  'CLAIM_SUBMITTED',
  'ESCALATED',
  'VERIFIED',
  'READY_FOR_PICKUP',
];

// ─── Item types list ─────────────────────────────────────────────────────────
const List<String> _kItemTypes = [
  'National ID',
  'Passport',
  'Driving Licence',
  'Bank Card',
  'Student Card',
  'Wallet',
  'Bag',
  'Glasses',
  'Keys',
  'Phone',
  'Other',
];

const Map<String, String> _kItemTypeToApiValue = {
  'National ID': 'NATIONAL_ID',
  'Passport': 'PASSPORT',
  'Driving Licence': 'DRIVING_LICENCE',
  'Bank Card': 'BANK_CARD',
  'Student Card': 'STUDENT_CARD',
  'Wallet': 'WALLET',
  'Bag': 'BAG',
  'Glasses': 'GLASSES',
  'Keys': 'KEYS',
  'Phone': 'PHONE',
  'Other': 'OTHER',
};

const Set<String> _kSensitivePublicItemTypes = {
  'NATIONAL_ID',
  'PASSPORT',
  'DRIVING_LICENCE',
  'BANK_CARD',
  'STUDENT_CARD',
};

const List<String> _kGeneralPublicItemTypes = [
  'Wallet',
  'Bag',
  'Glasses',
  'Keys',
  'Phone',
  'Other',
];

String _publicStatusLabel(String? raw) {
  final value = (raw ?? '').trim().toUpperCase();
  switch (value) {
    case 'CLAIM_SUBMITTED':
      return 'Claimed';
    case 'READY_FOR_PICKUP':
      return 'Ready for Pickup';
    case 'UNMATCHED':
      return 'Unmatched';
    default:
      if (value.isEmpty) {
        return '-';
      }
      return value
          .toLowerCase()
          .split('_')
          .map(
            (segment) => segment.isEmpty
                ? segment
                : '${segment[0].toUpperCase()}${segment.substring(1)}',
          )
          .join(' ');
  }
}

// ─── Main Widget ──────────────────────────────────────────────────────────────

class PublicPortal extends StatefulWidget {
  const PublicPortal({super.key});
  @override
  State<PublicPortal> createState() => _PublicPortalState();
}

class _PublicPortalState extends State<PublicPortal>
    with SingleTickerProviderStateMixin {
  // Language
  String _lang = 'English (EN)';
  Map<String, String> get s => (_kStrings[_lang] ?? _kStrings['English (EN)'])!;

  // Search / Filter state
  final _searchController = TextEditingController();
  String _searchMode = 'all';
  String _selectedProvince = '';
  String _selectedDistrict = '';
  String _selectedType = '';
  String _selectedStatus = '';
  bool _loading = false;
  bool _hasSearched = false;
  bool _footerLoginHovered = false;
  String? _expandedFaq;

  // Citizen auth — listen so AppBar rebuilds on login/logout
  ClientAuthController? _clientAuth;
  bool? _lastKnownClientLoggedIn;

  // Results / pagination
  List<Map<String, dynamic>> _recentItems = [];
  List<Map<String, dynamic>> _searchResults = [];
  int _visibleCount = 8;
  static const int _pageSize = 8;

  late TapGestureRecognizer _submitGestureRecognizer;

  @override
  void initState() {
    super.initState();
    _submitGestureRecognizer = TapGestureRecognizer()
      ..onTap = _showSubmitHelpDialog;
    _loadRecentCases();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_clientAuth == null) {
      _clientAuth = getClientAuth(context.read<ApiService>());
      _lastKnownClientLoggedIn = _clientAuth!.isLoggedIn;
      _clientAuth!.addListener(_onClientAuthChanged);
    }
  }

  void _onClientAuthChanged() {
    if (!mounted || _clientAuth == null) {
      return;
    }

    final isLoggedIn = _clientAuth!.isLoggedIn;
    final authChanged = _lastKnownClientLoggedIn != isLoggedIn;
    _lastKnownClientLoggedIn = isLoggedIn;

    setState(() {});

    if (!authChanged) {
      return;
    }

    if (_hasActiveQuery || _hasActiveFilters) {
      _search();
      return;
    }

    _loadRecentCases();
  }

  @override
  void dispose() {
    _clientAuth?.removeListener(_onClientAuthChanged);
    _searchController.dispose();
    _submitGestureRecognizer.dispose();
    super.dispose();
  }

  String get _allProvincesLabel => s['allProvinces'] ?? 'All Provinces';
  String get _allDistrictsLabel => s['allDistricts']!;
  String get _allTypesLabel => s['allTypes']!;
  String get _allStatusesLabel => s['allStatuses']!;

  List<String> get _districtOptions {
    if (_selectedProvince.isEmpty || _selectedProvince == _allProvincesLabel) {
      return kRwandaProvinces.values.expand((d) => d).toList()..sort();
    }
    return List<String>.from(kRwandaProvinces[_selectedProvince] ?? [])..sort();
  }

  double _portalScale(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < 360) return 0.78;
    if (width < 400) return 0.84;
    if (width < 520) return 0.9;
    if (width < 760) return 0.98;
    return 1.0;
  }

  double _sp(BuildContext context, double size, {double? min}) {
    final scaled = size * _portalScale(context);
    if (min != null && scaled < min) {
      return min;
    }
    return scaled;
  }

  bool _isPhoneWidth(BuildContext context) =>
      MediaQuery.of(context).size.width < 520;

  bool _isCompactPhoneWidth(BuildContext context) =>
      MediaQuery.of(context).size.width < 380;

  bool get _hasActiveFilters =>
      _selectedProvince.isNotEmpty ||
      _selectedDistrict.isNotEmpty ||
      _selectedType.isNotEmpty ||
      _selectedStatus.isNotEmpty;

  bool get _hasActiveQuery => _searchController.text.trim().isNotEmpty;

  List<String> get _availableItemTypes =>
      _searchMode == 'general' ? _kGeneralPublicItemTypes : _kItemTypes;

  String _formatItemType(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) {
      return 'Unknown';
    }

    return value
        .toLowerCase()
        .split('_')
        .map(
          (segment) => segment.isEmpty
              ? segment
              : '${segment[0].toUpperCase()}${segment.substring(1)}',
        )
        .join(' ');
  }

  bool _isSensitiveItem(Map<String, dynamic> item) {
    final category = item['category']?.toString().toUpperCase();
    final itemType = item['item_type']?.toString().toUpperCase() ?? '';
    return category == 'SENSITIVE_DOCUMENT' ||
        _kSensitivePublicItemTypes.contains(itemType);
  }

  String _photoUrl(Map<String, dynamic> item) {
    final auth = context.read<AuthController>();
    return resolvePhotoUrl(
      auth.apiService.client.options.baseUrl,
      item['photo_path']?.toString(),
    );
  }

  List<Map<String, dynamic>> _itemsForActiveMode(
    List<Map<String, dynamic>> items,
  ) {
    return items.where((item) {
      final sensitive = _isSensitiveItem(item);
      if (_searchMode == 'general') {
        return !sensitive;
      }
      if (_searchMode == 'document') {
        return sensitive;
      }
      return true;
    }).toList();
  }

  void _switchSearchMode(String mode) {
    if (_searchMode == mode) {
      return;
    }

    setState(() {
      _searchMode = mode;
      if (_selectedType.isNotEmpty &&
          !_availableItemTypes.contains(_selectedType)) {
        _selectedType = '';
      }
      if (!_hasActiveQuery && !_hasActiveFilters) {
        _hasSearched = false;
        _searchResults = [];
        _visibleCount = _pageSize;
      }
    });

    if (_hasActiveQuery || _hasActiveFilters) {
      _search();
    }
  }

  void _resetSearchState() {
    setState(() {
      _loading = false;
      _hasSearched = false;
      _searchResults = [];
      _visibleCount = _pageSize;
    });
  }

  Future<void> _loadRecentCases() async {
    try {
      final api = context.read<AuthController>().apiService.client;
      final response = await api.get<List<dynamic>>(
        '/public/cases/recent',
        queryParameters: {'limit': 24},
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _recentItems = (response.data ?? [])
            .map((e) => e as Map<String, dynamic>)
            .toList();
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _recentItems = []);
    }
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty && !_hasActiveFilters) {
      _resetSearchState();
      return;
    }

    setState(() {
      _loading = true;
      _hasSearched = true;
      _visibleCount = _pageSize;
    });

    try {
      final api = context.read<AuthController>().apiService.client;
      final params = <String, dynamic>{};

      if (_searchMode == 'general') {
        params['category'] = 'GENERAL_ITEM';
      } else if (_searchMode == 'document') {
        params['category'] = 'SENSITIVE_DOCUMENT';
      }

      if (query.isNotEmpty) {
        if (_searchMode == 'general') {
          params['q'] = query;
        } else if (_searchMode == 'all') {
          params['q'] = query;
          params['document_number'] = query;
          params['reference_code'] = query;
        } else {
          params['document_number'] = query;
          params['reference_code'] = query;
        }
      }

      if (_selectedProvince.isNotEmpty &&
          _selectedProvince != _allProvincesLabel) {
        params['province'] = _selectedProvince;
      }
      if (_selectedDistrict.isNotEmpty &&
          _selectedDistrict != _allDistrictsLabel) {
        params['district'] = _selectedDistrict;
      }
      if (_selectedType.isNotEmpty && _selectedType != _allTypesLabel) {
        params['item_type'] =
            _kItemTypeToApiValue[_selectedType] ?? _selectedType;
      }
      if (_selectedStatus.isNotEmpty && _selectedStatus != _allStatusesLabel) {
        params['status'] = _selectedStatus;
      }

      final response = await api.get<List<dynamic>>(
        '/public/cases/search',
        queryParameters: params,
      );
      final rows = (response.data ?? [])
          .map((e) => e as Map<String, dynamic>)
          .toList();
      setState(() => _searchResults = rows);
    } catch (_) {
      if (mounted) {
        setState(() => _searchResults = []);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Search failed. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showSubmitHelpDialog() {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.volunteer_activism, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                s['foundTitle']!,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Sensitive items section
              Row(
                children: [
                  const Icon(Icons.security, color: AppColors.danger, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    s['foundSensitiveTitle'] ?? 'Sensitive Items',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.danger,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                s['foundSensitiveBody'] ??
                    'National ID, Passport, Bank Card, Driving Licence, Student Card — bring to the nearest district office or police station.',
                style: const TextStyle(fontSize: 13, height: 1.55),
              ),
              const Divider(height: 24),
              // Non-sensitive items section
              Row(
                children: [
                  const Icon(Icons.inventory_2_outlined, color: AppColors.success, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    s['foundNonSensitiveTitle'] ?? 'Non-Sensitive Items',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.success,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                s['foundNonSensitiveBody'] ??
                    'Phone, wallet, bag, glasses, keys, etc. — keep it and post it on this portal so the owner can contact you via chat.',
                style: const TextStyle(fontSize: 13, height: 1.55),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(s['understood']!),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(dialogCtx);
              context.go('/post-item');
            },
            icon: const Icon(Icons.add_circle_outline, size: 18),
            label: Text(
              s['postFoundItemBtn'] ?? 'Post a Found Item',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCaseDetails(Map<String, dynamic> item) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CaseDetailsDialog(item: item, lang: _lang),
    );
  }

  void _applyLanguage(String lang) {
    setState(() {
      _lang = lang;
      _selectedProvince = '';
      _selectedDistrict = '';
      _selectedType = '';
      _selectedStatus = '';
    });
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final displayItems = _hasSearched
        ? _searchResults
        : _itemsForActiveMode(_recentItems);
    final visible = displayItems.take(_visibleCount).toList();
    final mediaQuery = MediaQuery.of(context);
    final scale = _portalScale(context);

    return MediaQuery(
      data: mediaQuery.copyWith(textScaler: TextScaler.linear(scale)),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F9FB),
        appBar: _buildAppBar(context),
        body: SingleChildScrollView(
          child: Column(
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      _isPhoneWidth(context) ? 14 : 20,
                      _isPhoneWidth(context) ? 20 : 28,
                      _isPhoneWidth(context) ? 14 : 20,
                      0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHero(),
                        SizedBox(height: _isPhoneWidth(context) ? 20 : 28),
                        LayoutBuilder(
                          builder: (ctx, constraints) {
                            final isWide = constraints.maxWidth > 760;
                            if (isWide) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 7,
                                    child: _buildLeftColumn(
                                      visible,
                                      displayItems.length,
                                    ),
                                  ),
                                  const SizedBox(width: 28),
                                  SizedBox(width: 280, child: _buildSidebar()),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                _buildLeftColumn(visible, displayItems.length),
                                const SizedBox(height: 28),
                                _buildSidebar(),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: _isPhoneWidth(context) ? 28 : 40),
              _buildSecurityBanner(),
              _buildFooter(),
            ],
          ),
        ),
      ),
    );
  }

  // ─── AppBar ───────────────────────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isNarrow = screenWidth < 520;
    final isVeryNarrow = screenWidth < 380;

    return AppBar(
      backgroundColor: AppColors.primary,
      toolbarHeight: 72,
      titleSpacing: isVeryNarrow ? 10 : 16,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.find_in_page,
            color: AppColors.accent,
            size: isVeryNarrow ? 24 : 28,
          ),
          SizedBox(width: isVeryNarrow ? 8 : 10),
          Flexible(
            child: Text(
              isNarrow ? 'Lost & Found - RW' : s['title']!,
              style: TextStyle(
                fontSize: _sp(context, isVeryNarrow ? 15 : 17, min: 14),
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      actions: [
        if (!isNarrow) ...[
          _buildLangDropdown(),
          const SizedBox(width: 4),
          _buildClientAccountButton(isNarrow: false),
          const SizedBox(width: 4),
        ],
        if (isNarrow)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Material(
              color: Colors.white.withAlpha(18),
              borderRadius: BorderRadius.circular(10),
              child: PopupMenuButton<String>(
                tooltip: 'Language',
                initialValue: _lang,
                color: Colors.white,
                onSelected: _applyLanguage,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                icon: const Icon(Icons.language, size: 20, color: Colors.white),
                itemBuilder: (context) => _kStrings.keys.map((lang) {
                  return PopupMenuItem<String>(
                    value: lang,
                    child: Row(
                      children: [
                        Icon(
                          _lang == lang ? Icons.check_circle : Icons.language,
                          size: 16,
                          color: _lang == lang
                              ? AppColors.primary
                              : Colors.grey[700],
                        ),
                        const SizedBox(width: 8),
                        Text(lang, style: const TextStyle(fontSize: 13)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        if (isNarrow) _buildClientAccountButton(isNarrow: true),
        if (isNarrow)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: Material(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                onTap: _showSubmitHelpDialog,
                borderRadius: BorderRadius.circular(10),
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(
                    Icons.add_circle_outline,
                    size: 20,
                    color: Color(0xFF1C2B36),
                  ),
                ),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: ElevatedButton.icon(
              onPressed: _showSubmitHelpDialog,
              icon: const Icon(Icons.add_circle_outline, size: 18),
              label: Text(
                s['submitClaim']!,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: const Color(0xFF1C2B36),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
            ),
          ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildClientAccountButton({required bool isNarrow}) {
    final clientAuth = getClientAuth(context.read<ApiService>());

    if (clientAuth.isLoggedIn) {
      final name = clientAuth.clientUser?['full_name'] as String? ?? 'Account';
      final initials = name
          .trim()
          .split(' ')
          .take(2)
          .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
          .join();
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 10, horizontal: isNarrow ? 2 : 4),
        child: PopupMenuButton<String>(
          tooltip: name,
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          onSelected: (v) {
            if (v == 'dashboard') {
              context.push('/citizen-dashboard');
            } else if (v == 'logout') {
              clientAuth.logout();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              enabled: false,
              child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 'dashboard',
              child: Row(children: [
                const Icon(Icons.dashboard_outlined, size: 16, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(s['myAccount'] ?? 'My Dashboard',
                    style: const TextStyle(fontSize: 13)),
              ]),
            ),
            PopupMenuItem(
              value: 'logout',
              child: Row(children: [
                const Icon(Icons.logout, size: 16, color: Colors.red),
                const SizedBox(width: 8),
                Text(s['signOut'] ?? 'Sign Out',
                    style: const TextStyle(color: Colors.red, fontSize: 13)),
              ]),
            ),
          ],
          child: CircleAvatar(
            radius: 17,
            backgroundColor: AppColors.accent,
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: const TextStyle(
                  color: Color(0xFF1C2B36),
                  fontSize: 12,
                  fontWeight: FontWeight.bold),
            ),
          ),
        ),
      );
    }

    if (isNarrow) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Material(
          color: Colors.white.withAlpha(18),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: () async {
              await showClientAuthDialog(context);
            },
            borderRadius: BorderRadius.circular(10),
            child: const Padding(
              padding: EdgeInsets.all(10),
              child: Icon(Icons.person_outline, size: 20, color: Colors.white),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: OutlinedButton.icon(
        onPressed: () async {
          await showClientAuthDialog(context);
        },
        icon: const Icon(Icons.person_outline, size: 16, color: Colors.white),
        label: Text(s['signIn'] ?? 'Sign In',
            style: const TextStyle(color: Colors.white, fontSize: 13)),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.white54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
      ),
    );
  }

  Widget _buildLangDropdown() {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: _lang,
        dropdownColor: AppColors.primary,
        icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white70),
        style: const TextStyle(color: Colors.white, fontSize: 13),
        onChanged: (v) => v != null ? _applyLanguage(v) : null,
        items: _kStrings.keys.map((lang) {
          return DropdownMenuItem<String>(
            value: lang,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.language, color: Colors.white70, size: 16),
                const SizedBox(width: 6),
                Text(lang, style: const TextStyle(color: Colors.white)),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ─── Hero ─────────────────────────────────────────────────────────────────

  Widget _buildHero() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s['welcome']!,
          style: TextStyle(
            fontSize: _sp(context, 28, min: 22),
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          s['subtitle']!,
          style: TextStyle(
            fontSize: _sp(context, 16, min: 13),
            color: Colors.grey[700],
          ),
        ),
      ],
    );
  }

  // ─── Left Column: search box + grid ──────────────────────────────────────

  Widget _buildLeftColumn(List<Map<String, dynamic>> visible, int total) {
    final compact = _isPhoneWidth(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSearchCard(),
        SizedBox(height: compact ? 24 : 32),
        compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s['recentTitle']!,
                    style: TextStyle(
                      fontSize: _sp(context, 20, min: 17),
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${s['showing']!} ${visible.length} ${s['of']!} $total ${s['results']!}',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: _sp(context, 13, min: 11),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: Text(
                      s['recentTitle']!,
                      style: TextStyle(
                        fontSize: _sp(context, 20, min: 18),
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '${s['showing']!} ${visible.length} ${s['of']!} $total ${s['results']!}',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: _sp(context, 13, min: 12),
                    ),
                  ),
                ],
              ),
        const SizedBox(height: 16),
        _loading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            : visible.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: Text(
                    s['noResults']!,
                    style: TextStyle(color: Colors.grey[600], fontSize: 16),
                  ),
                ),
              )
            : _buildGrid(visible),
        const SizedBox(height: 20),
        if (!_loading && visible.length < total)
          Center(
            child: OutlinedButton.icon(
              onPressed: () =>
                  setState(() => _visibleCount = _visibleCount + _pageSize),
              icon: const Icon(Icons.expand_more),
              label: Text(s['loadMore']!),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
            ),
          ),
        const SizedBox(height: 28),
      ],
    );
  }

  // ─── Search Card ─────────────────────────────────────────────────────────

  Widget _buildSearchCard() {
    final compact = _isPhoneWidth(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.lightBlueFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withAlpha(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.all(compact ? 14 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ChoiceChip(
                      label: Text(s['allSearch']!),
                      selected: _searchMode == 'all',
                      onSelected: (_) => _switchSearchMode('all'),
                    ),
                    ChoiceChip(
                      label: Text(s['docSearch']!),
                      selected: _searchMode == 'document',
                      onSelected: (_) => _switchSearchMode('document'),
                    ),
                    ChoiceChip(
                      label: Text(s['generalSearch']!),
                      selected: _searchMode == 'general',
                      onSelected: (_) => _switchSearchMode('general'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Search input + button
                LayoutBuilder(
                  builder: (ctx, c) {
                    final isNarrow = c.maxWidth < 420;
                    return isNarrow
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildSearchField(),
                              const SizedBox(height: 10),
                              _buildSearchButton(fullWidth: true),
                            ],
                          )
                        : Row(
                            children: [
                              Expanded(child: _buildSearchField()),
                              const SizedBox(width: 10),
                              _buildSearchButton(),
                            ],
                          );
                  },
                ),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (ctx, c) {
                    final useSingleRow = c.maxWidth >= 760;
                    final denseDesktop = c.maxWidth < 980;
                    final filterWidgets = [
                      _buildFilterChip(
                        label: s['provinceLbl'] ?? 'Province',
                        value: _selectedProvince.isEmpty
                            ? _allProvincesLabel
                            : _selectedProvince,
                        dense: denseDesktop,
                        options: [
                          _allProvincesLabel,
                          ...kRwandaProvinces.keys,
                        ],
                        onChanged: (v) {
                          setState(() {
                            _selectedProvince = (v == _allProvincesLabel)
                                ? ''
                                : (v ?? '');
                            _selectedDistrict = '';
                          });
                          _search();
                        },
                      ),
                      _buildFilterChip(
                        label: s['districtLbl']!,
                        value: _selectedDistrict.isEmpty
                            ? _allDistrictsLabel
                            : _selectedDistrict,
                        dense: denseDesktop,
                        options: [
                          _allDistrictsLabel,
                          ..._districtOptions,
                        ],
                        onChanged: (v) {
                          setState(() {
                            _selectedDistrict = (v == _allDistrictsLabel)
                                ? ''
                                : (v ?? '');
                          });
                          _search();
                        },
                      ),
                      _buildFilterChip(
                        label: s['itemTypeLbl']!,
                        value: _selectedType.isEmpty
                            ? _allTypesLabel
                            : _selectedType,
                        dense: denseDesktop,
                        options: [_allTypesLabel, ..._availableItemTypes],
                        onChanged: (v) {
                          setState(
                            () => _selectedType = (v == _allTypesLabel)
                                ? ''
                                : (v ?? ''),
                          );
                          _search();
                        },
                      ),
                      _buildFilterChip(
                        label: s['statusLbl']!,
                        value: _selectedStatus.isEmpty
                            ? _allStatusesLabel
                            : _selectedStatus,
                        dense: denseDesktop,
                        options: [_allStatusesLabel, ..._kPublicStatuses],
                        onChanged: (v) {
                          setState(
                            () => _selectedStatus = (v == _allStatusesLabel)
                                ? ''
                                : (v ?? ''),
                          );
                          _search();
                        },
                        labelBuilder: _publicStatusLabel,
                      ),
                    ];

                    if (useSingleRow) {
                      return Row(
                        children: [
                          for (var i = 0; i < filterWidgets.length; i++) ...[
                            Expanded(child: filterWidgets[i]),
                            if (i < filterWidgets.length - 1)
                              SizedBox(width: denseDesktop ? 8 : 10),
                          ],
                        ],
                      );
                    }

                    final filterWidth = ((c.maxWidth - 10) / 2).clamp(
                      120.0,
                      320.0,
                    );
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: filterWidgets
                          .map(
                            (widget) =>
                                SizedBox(width: filterWidth, child: widget),
                          )
                          .toList(),
                    );
                  },
                ),
                const SizedBox(height: 14),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${s['foundItem']!} ',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                        ),
                      ),
                      TextSpan(
                        text: s['submitHere']!,
                        recognizer: _submitGestureRecognizer,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.underline,
                          fontSize: 14,
                        ),
                      ),
                      TextSpan(
                        text: s['foundItemSuffix']!,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    final compact = _isPhoneWidth(context);
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() {});
        if (value.trim().isEmpty && !_hasActiveFilters && _hasSearched) {
          _resetSearchState();
        }
      },
      onSubmitted: (_) => _search(),
      decoration: InputDecoration(
        hintText: _searchMode == 'general'
            ? s['searchHintGeneral']!
            : (_searchMode == 'document'
                  ? s['searchHintDoc']!
                  : s['searchHintAll']!),
        hintStyle: TextStyle(
          color: Colors.grey[500],
          fontSize: compact ? 12 : 14,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: compact ? 10 : 14,
        ),
        suffixIcon: _hasActiveQuery
            ? IconButton(
                onPressed: () {
                  _searchController.clear();
                  if (_hasActiveFilters) {
                    _search();
                  } else {
                    _resetSearchState();
                  }
                },
                icon: Icon(Icons.close, size: compact ? 18 : 20),
              )
            : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        isDense: compact,
      ),
    );
  }

  Widget _buildSearchButton({bool fullWidth = false}) {
    final compact = _isPhoneWidth(context);
    return SizedBox(
      height: compact ? 40 : 50,
      width: fullWidth ? double.infinity : (compact ? 118 : null),
      child: ElevatedButton.icon(
        onPressed: _search,
        icon: Icon(
          Icons.search,
          size: _sp(context, compact ? 16 : 20, min: 15),
        ),
        label: Text(
          s['searchBtn']!,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: _sp(context, compact ? 12.5 : 15, min: 11.5),
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: const Color(0xFF1C2B36),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 24),
          visualDensity: compact
              ? VisualDensity.compact
              : VisualDensity.standard,
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
    bool dense = false,
    String Function(String)? labelBuilder,
  }) {
    final compact = _isCompactPhoneWidth(context) || _isPhoneWidth(context);
    final tight = compact || dense;
    final selectedLabel = labelBuilder != null && options.contains(value)
        ? labelBuilder(value)
        : value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: _sp(context, tight ? 10.5 : 12, min: 10),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: tight ? 36 : 44,
          constraints: BoxConstraints(
            minWidth: compact ? 0 : 120,
            maxWidth: double.infinity,
          ),
          padding: EdgeInsets.symmetric(horizontal: tight ? 8 : 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: options.contains(value) ? value : options.first,
              icon: Icon(
                Icons.keyboard_arrow_down,
                color: Colors.grey,
                size: tight ? 17 : 20,
              ),
              selectedItemBuilder: (_) => options.map((o) {
                final display = labelBuilder != null ? labelBuilder(o) : o;
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    display == _allStatusesLabel
                        ? display
                        : (o == value ? selectedLabel : display),
                    style: TextStyle(fontSize: tight ? 11 : 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              items: options.map((o) {
                final display = labelBuilder != null ? labelBuilder(o) : o;
                return DropdownMenuItem(
                  value: o,
                  child: Text(
                    display,
                    style: TextStyle(fontSize: tight ? 11 : 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  // ─── Items Grid ───────────────────────────────────────────────────────────

  Widget _buildGrid(List<Map<String, dynamic>> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < 520) {
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              mainAxisExtent: width < 380 ? 266 : 286,
            ),
            itemCount: items.length,
            itemBuilder: (_, i) => _buildItemCard(items[i]),
          );
        }

        if (width < 760) {
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              mainAxisExtent: 300,
            ),
            itemCount: items.length,
            itemBuilder: (_, i) => _buildItemCard(items[i]),
          );
        }

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: width >= 820 ? 3 : 2,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            mainAxisExtent: width >= 820 ? 292 : 300,
          ),
          itemCount: items.length,
          itemBuilder: (_, i) => _buildItemCard(items[i]),
        );
      },
    );
  }

  static IconData _iconForType(String type) {
    final t = type.toLowerCase().replaceAll('_', ' ');
    if (t.contains('national id')) return Icons.badge;
    if (t.contains('passport')) return Icons.book;
    if (t.contains('wallet')) return Icons.account_balance_wallet;
    if (t.contains('phone')) return Icons.smartphone;
    if (t.contains('bag')) return Icons.shopping_bag;
    if (t.contains('key')) return Icons.key;
    if (t.contains('glasses')) return Icons.remove_red_eye;
    if (t.contains('card')) return Icons.credit_card;
    if (t.contains('licence') || t.contains('license')) return Icons.drive_eta;
    return Icons.inventory_2;
  }

  static List<Color> _gradientForType(String type) {
    final palettes = <List<Color>>[
      [
        const Color(0x332D8CFF),
        const Color(0x26FFD54F),
        const Color(0x1FFF8A3D),
      ],
      [
        const Color(0x2B4FC3F7),
        const Color(0x2EFFC107),
        const Color(0x24FF7043),
      ],
      [
        const Color(0x304285F4),
        const Color(0x26FFCA28),
        const Color(0x22FB8C00),
      ],
    ];
    final normalized = type.toUpperCase().trim();
    final index = normalized.isEmpty
        ? 0
        : normalized.codeUnits.fold<int>(0, (sum, code) => sum + code) %
              palettes.length;
    return palettes[index];
  }

  Widget _buildItemCard(Map<String, dynamic> item) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 230;
        final crampedCard =
            constraints.maxHeight.isFinite &&
            constraints.maxHeight < (compact ? 280 : 310);
        final isSensitive = _isSensitiveItem(item);
        final photoUrl = _photoUrl(item);
        final title = (item['title']?.toString().trim().isNotEmpty ?? false)
            ? item['title'].toString().trim()
            : _formatItemType(item['item_type']?.toString());
        final description = item['description']?.toString().trim() ?? '';
        final submittedTo = item['pickup_point_name']?.toString().trim() ?? '';
        final foundAt = '${item['district'] ?? '–'}, ${item['sector'] ?? '–'}';
        final documentNumber = item['document_number']?.toString().trim() ?? '';
        final thirdDetailLabel = isSensitive && documentNumber.isNotEmpty
            ? s['documentMeta']!
            : (description.isNotEmpty
                  ? s['descriptionMeta']!
                  : s['itemTypeMeta']!);
        final thirdDetailValue = isSensitive && documentNumber.isNotEmpty
            ? documentNumber
            : (description.isNotEmpty
                  ? description
                  : _formatItemType(item['item_type']?.toString()));
        final thirdDetailIcon = isSensitive && documentNumber.isNotEmpty
            ? Icons.badge_outlined
            : (description.isNotEmpty
                  ? Icons.notes_outlined
                  : Icons.category_outlined);
        final labelStyle = TextStyle(
          color: Colors.grey[600],
          fontSize: _sp(context, compact ? 8.8 : 9.6, min: 8.2),
          fontWeight: FontWeight.w700,
        );
        final valueStyle = TextStyle(
          color: AppColors.textPrimary,
          fontSize: _sp(context, compact ? 8.8 : 9.8, min: 8.2),
          fontWeight: FontWeight.w600,
          height: 1.2,
        );

        Widget detailRow(String label, String value, {IconData? icon}) {
          return Padding(
            padding: EdgeInsets.only(bottom: crampedCard ? 4 : 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: compact ? 68 : 76,
                  child: Row(
                    children: [
                      if (icon != null) ...[
                        Icon(
                          icon,
                          size: compact ? 11 : 12,
                          color: Colors.grey[500],
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          label,
                          style: labelStyle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    value.isEmpty ? '-' : value,
                    style: valueStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.lightBlueFill, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(10),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (photoUrl.isNotEmpty)
                      ClipRRect(
                        child: Image.network(
                          photoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (ctx, e, s) =>
                              Container(color: const Color(0xFFE8EEF2)),
                        ),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          gradient: isSensitive
                              ? RadialGradient(
                                  center: const Alignment(-0.25, -0.35),
                                  radius: 1.15,
                                  colors: _gradientForType(
                                    '${item['item_type'] ?? ''}',
                                  ),
                                  stops: const [0.12, 0.56, 1.0],
                                )
                              : const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFFE5EFE9),
                                    Color(0xFFF1F7F3),
                                  ],
                                ),
                        ),
                        child: Center(
                          child: Icon(
                            _iconForType(item['item_type'] ?? ''),
                            size: compact ? 34 : 42,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withAlpha(25),
                            Colors.black.withAlpha(150),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: compact ? 8 : 10,
                      right: compact ? 8 : 10,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 8 : 10,
                          vertical: compact ? 4 : 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withAlpha(150),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white.withAlpha(40)),
                        ),
                        child: Text(
                          _publicStatusLabel(item['status']?.toString()),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: _sp(
                              context,
                              compact ? 8.2 : 9.0,
                              min: 7.8,
                            ),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: compact ? 8 : 10,
                      right: compact ? 8 : 10,
                      bottom: compact ? 8 : 10,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  title,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: _sp(
                                      context,
                                      compact ? 12.5 : 13.5,
                                      min: 11,
                                    ),
                                    shadows: const [
                                      Shadow(
                                        color: Colors.black54,
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _formatItemType(
                                    item['item_type']?.toString(),
                                  ),
                                  style: TextStyle(
                                    color: Colors.white.withAlpha(230),
                                    fontSize: _sp(
                                      context,
                                      compact ? 9.5 : 10.5,
                                      min: 8.8,
                                    ),
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 7 : 8,
                              vertical: compact ? 4 : 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withAlpha(135),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withAlpha(35),
                              ),
                            ),
                            child: Text(
                              '${item['found_date'] ?? '–'}',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: _sp(
                                  context,
                                  compact ? 8.6 : 9.3,
                                  min: 8,
                                ),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  compact ? 8 : 10,
                  compact ? 8 : 10,
                  compact ? 8 : 10,
                  4,
                ),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 7 : 8,
                    vertical: crampedCard ? 6 : (compact ? 7 : 8),
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.lightBlueFill),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      detailRow(
                        s['foundAtMeta']!,
                        foundAt,
                        icon: Icons.place_outlined,
                      ),
                      detailRow(
                        s['submittedMeta']!,
                        submittedTo,
                        icon: Icons.storefront_outlined,
                      ),
                      detailRow(
                        thirdDetailLabel,
                        thirdDetailValue,
                        icon: thirdDetailIcon,
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  compact ? 8 : 10,
                  0,
                  compact ? 8 : 10,
                  compact ? 8 : 10,
                ),
                child: ElevatedButton(
                  onPressed: () => _showCaseDetails(item),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: const Color(0xFF1C2B36),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                    padding: EdgeInsets.symmetric(vertical: compact ? 8 : 10),
                  ),
                  child: Text(
                    s['viewDetails']!,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: _sp(context, compact ? 12 : 13, min: 11),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ─── Right Sidebar ────────────────────────────────────────────────────────

  Widget _buildSidebar() {
    final faqAnswers = {
      s['faq1Q']!: s['faq1A']!,
      s['faq2Q']!: s['faq2A']!,
      s['faq3Q']!: s['faq3A']!,
    };
    final disableMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final motionDuration = disableMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // How It Works
        _sideCard(
          title: s['howItWorks']!,
          child: Column(
            children: [
              _stepRow(Icons.search, s['step1']!),
              _stepArrow(),
              _stepRow(Icons.phone_android, s['step2']!),
              _stepArrow(),
              _stepRow(Icons.check_circle_outline, s['step3']!),
            ],
          ),
        ),
        const SizedBox(height: 20),
        // FAQ
        _sideCard(
          title: s['faqTitle']!,
          child: Column(
            children: faqAnswers.entries.map((e) {
              final expanded = _expandedFaq == e.key;
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _expandedFaq = expanded ? null : e.key;
                    });
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                e.key,
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 14,
                                  fontWeight: expanded
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            AnimatedRotation(
                              turns: expanded ? 0.25 : 0,
                              duration: motionDuration,
                              curve: Curves.easeOutCubic,
                              child: const Icon(
                                Icons.chevron_right,
                                color: AppColors.primary,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                        AnimatedSize(
                          duration: motionDuration,
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: expanded
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Text(
                                    e.value,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 13,
                                      height: 1.55,
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _sideCard({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(_isPhoneWidth(context) ? 14 : 18),
      decoration: BoxDecoration(
        color: AppColors.lightBlueFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: _sp(context, 16, min: 14),
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _stepRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: _sp(context, 28, min: 22), color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: Colors.grey[800],
              fontSize: _sp(context, 13, min: 12),
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _stepArrow() {
    return const Padding(
      padding: EdgeInsets.only(left: 4, top: 2, bottom: 2),
      child: Icon(Icons.arrow_drop_down, color: AppColors.secondary, size: 28),
    );
  }

  // ─── Security Banner ──────────────────────────────────────────────────────

  Widget _buildSecurityBanner() {
    return Container(
      width: double.infinity,
      color: AppColors.lightBlueFill,
      padding: EdgeInsets.symmetric(
        vertical: _isPhoneWidth(context) ? 20 : 28,
        horizontal: _isPhoneWidth(context) ? 16 : 28,
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 20,
        runSpacing: 12,
        children: [
          Icon(
            Icons.lock,
            size: _sp(context, 48, min: 36),
            color: AppColors.primary,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['secureTitle']!,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: _sp(context, 18, min: 15),
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  s['secureBody']!,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: _sp(context, 14, min: 12),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    final compact = _isPhoneWidth(context);
    return Container(
      width: double.infinity,
      color: const Color(0xFFEAF2F6),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 16 : 24,
        vertical: compact ? 18 : 22,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 12,
            spacing: 12,
            children: [
              Text(
                'Rwanda Lost & Found System',
                style: TextStyle(
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w600,
                  fontSize: _sp(context, 13, min: 12),
                ),
              ),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _footerLoginHovered = true),
                onExit: (_) => setState(() => _footerLoginHovered = false),
                child: GestureDetector(
                  onTap: () => context.go('/login'),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _footerLoginHovered
                          ? AppColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOut,
                      style: TextStyle(
                        color: _footerLoginHovered
                            ? Colors.white
                            : AppColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: _sp(context, 13, min: 12),
                      ),
                      child: Text(s['loginLink']!),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Case Details Dialog (multi-step) ─────────────────────────────────────────

class _CaseDetailsDialog extends StatefulWidget {
  final Map<String, dynamic> item;
  final String lang;
  const _CaseDetailsDialog({required this.item, required this.lang});
  @override
  State<_CaseDetailsDialog> createState() => _CaseDetailsDialogState();
}

class _CaseDetailsDialogState extends State<_CaseDetailsDialog> {
  int _step = 0;
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _documentCtrl = TextEditingController();
  final _proofCtrl = TextEditingController();
  final _appearanceCtrl = TextEditingController();
  final _lostLocationCtrl = TextEditingController();
  final _colorsCtrl = TextEditingController();
  final _evidenceCtrl = TextEditingController();
  final _extraNotesCtrl = TextEditingController();
  final _passportExpiryCtrl = TextEditingController();
  final _bankAccountCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _busy = false;
  bool _citizenClaimLoading = false;
  int? _claimId;
  String? _citizenClaimStatus;
  String? _errorMsg;
  String? _nextStatus;
  final Set<String> _drivingCategories = {};

  Map<String, String> get s =>
      (_kStrings[widget.lang] ?? _kStrings['English (EN)'])!;

  bool get _isSensitive {
    final category = widget.item['category']?.toString().toUpperCase();
    final itemType = widget.item['item_type']?.toString().toUpperCase() ?? '';
    return category == 'SENSITIVE_DOCUMENT' ||
        _kSensitivePublicItemTypes.contains(itemType);
  }

  String get _itemType =>
      widget.item['item_type']?.toString().toUpperCase() ?? '';

  Map<String, dynamic>? get _collectionRulesMap {
    final raw = widget.item['collection_rules'];
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((key, value) => MapEntry('$key', value));
    }
    return null;
  }

  bool get _isCitizenHostedGeneralCase =>
      !_isSensitive && widget.item['posted_by_client_id'] != null;

  RegistryCollectionRules get _collectionRules =>
      RegistryCollectionRules.fromCollection(
        _collectionRulesMap,
        itemTypeFallback: _itemType,
      );

  bool get _requiresOtp => _itemType == 'NATIONAL_ID';

  int get _finalStepIndex => _requiresOtp ? 3 : 2;

  String get _photoUrl {
    final auth = context.read<AuthController>();
    return resolvePhotoUrl(
      auth.apiService.client.options.baseUrl,
      widget.item['photo_path']?.toString(),
    );
  }

  Future<void> _showPhotoPreviewDialog() async {
    if (_photoUrl.isEmpty) {
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.all(20),
          backgroundColor: Colors.black.withAlpha(215),
          child: Stack(
            children: [
              SizedBox(
                width: MediaQuery.of(dialogContext).size.width * 0.9,
                height: MediaQuery.of(dialogContext).size.height * 0.85,
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: Center(
                    child: Image.network(
                      _photoUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (ctx, e, s) => const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Image preview is not available.',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.close, color: Colors.white),
                  tooltip: 'Close',
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _displayItemType(String? raw) {
    final normalized = (raw ?? '').replaceAll('_', ' ').trim();
    if (normalized.isEmpty) {
      return '-';
    }
    return normalized
        .split(' ')
        .map(
          (part) => part.isEmpty
              ? part
              : '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncClaimantIdentityFromSession();
      _loadCitizenClaimStatus();
    });
  }

  void _syncClaimantIdentityFromSession() {
    if (!_isCitizenHostedGeneralCase) return;
    final clientAuth = getClientAuth(context.read<ApiService>());
    final user = clientAuth.clientUser;
    final fullName = user?['full_name']?.toString() ?? '';
    final phone = user?['phone']?.toString() ?? '';
    if (_nameCtrl.text.trim().isEmpty && fullName.trim().isNotEmpty) {
      _nameCtrl.text = fullName.trim();
    }
    if (_phoneCtrl.text.trim().isEmpty && phone.trim().isNotEmpty) {
      _phoneCtrl.text = phone.trim();
    }
  }

  Future<void> _loadCitizenClaimStatus() async {
    if (!_isCitizenHostedGeneralCase || !mounted) return;
    final api = context.read<ApiService>();
    final clientAuth = getClientAuth(api);

    if (!clientAuth.isLoggedIn || clientAuth.clientToken == null) {
      if (mounted) {
        setState(() {
          _citizenClaimLoading = false;
          _citizenClaimStatus = null;
        });
      }
      return;
    }

    setState(() => _citizenClaimLoading = true);
    try {
      final res = await api.client.get<Map<String, dynamic>>(
        '/client/cases/${widget.item['id']}/my-claim',
        options: Options(
          headers: {'Authorization': 'Bearer ${clientAuth.clientToken}'},
        ),
      );
      final claim = res.data?['claim'];
      if (!mounted) return;
      if (claim is Map) {
        setState(() {
          _claimId = claim['id'] as int?;
          _citizenClaimStatus = claim['status']?.toString().toUpperCase();
        });
      } else {
        setState(() {
          _claimId = null;
          _citizenClaimStatus = null;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _claimId = null;
        _citizenClaimStatus = null;
      });
    } finally {
      if (mounted) setState(() => _citizenClaimLoading = false);
    }
  }

  Future<bool> _ensureCitizenLogin() async {
    final api = context.read<ApiService>();
    final clientAuth = getClientAuth(api);
    if (clientAuth.isLoggedIn) return true;
    final loggedIn = await showClientAuthDialog(
      context,
      message: 'Log in to claim and chat about this item.',
    );
    if (!loggedIn || !mounted) return false;
    _syncClaimantIdentityFromSession();
    await _loadCitizenClaimStatus();
    return true;
  }

  void _goToClaimStep() {
    _syncClaimantIdentityFromSession();
    setState(() => _step = 1);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _documentCtrl.dispose();
    _proofCtrl.dispose();
    _appearanceCtrl.dispose();
    _lostLocationCtrl.dispose();
    _colorsCtrl.dispose();
    _evidenceCtrl.dispose();
    _extraNotesCtrl.dispose();
    _passportExpiryCtrl.dispose();
    _bankAccountCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitClaim() async {
    if (_isCitizenHostedGeneralCase) {
      await _submitCitizenHostedClaim();
      return;
    }

    setState(() => _errorMsg = null);
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _errorMsg = 'Name is required.');
      return;
    }
    if (!_isSensitive && _phoneCtrl.text.trim().isEmpty) {
      setState(() => _errorMsg = 'Phone is required.');
      return;
    }
    setState(() => _busy = true);
    try {
      final proofAnswers = <String, dynamic>{};
      if (!_isSensitive) {
        if (_proofCtrl.text.trim().isNotEmpty) {
          proofAnswers['details'] = _proofCtrl.text.trim();
        }
      } else {
        proofAnswers['document_number'] = _documentCtrl.text.trim();
        switch (_itemType) {
          case 'PASSPORT':
            proofAnswers['expiry_date'] = _passportExpiryCtrl.text.trim();
            break;
          case 'BANK_CARD':
            proofAnswers['bank_account_number'] = _bankAccountCtrl.text.trim();
            break;
          case 'DRIVING_LICENCE':
            proofAnswers['categories'] = _drivingCategories.toList()..sort();
            break;
          default:
            break;
        }
      }

      final res = await context
          .read<AuthController>()
          .apiService
          .client
          .post<Map<String, dynamic>>(
            '/public/cases/${widget.item['id']}/claim',
            data: {
              'claimer_name': _nameCtrl.text.trim(),
              if (!_isSensitive) 'claimer_phone': _phoneCtrl.text.trim(),
              'proof_answers': proofAnswers,
            },
          );
      final claimId = res.data?['claim_id'] as int?;
      _nextStatus = res.data?['case_status']?.toString();
      if (claimId != null) {
        setState(() {
          _claimId = claimId;
          _step = (res.data?['requires_otp'] == true) ? 2 : _finalStepIndex;
        });
      }
    } on DioException catch (e) {
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Claim failed')
          : 'Claim failed';
      if (mounted) setState(() => _errorMsg = msg.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitCitizenHostedClaim() async {
    setState(() => _errorMsg = null);

    final loggedIn = await _ensureCitizenLogin();
    if (!loggedIn || !mounted) return;

    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _errorMsg = 'Name is required.');
      return;
    }
    if (_phoneCtrl.text.trim().isEmpty) {
      setState(() => _errorMsg = 'Phone is required.');
      return;
    }
    if (_appearanceCtrl.text.trim().isEmpty ||
        _lostLocationCtrl.text.trim().isEmpty ||
        _colorsCtrl.text.trim().isEmpty ||
        _evidenceCtrl.text.trim().isEmpty) {
      setState(
        () => _errorMsg =
            'Please describe appearance, where you lost it, colors, and ownership evidence.',
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final api = context.read<ApiService>();
      final clientAuth = getClientAuth(api);
      final res = await api.client.post<Map<String, dynamic>>(
        '/client/cases/${widget.item['id']}/claim',
        data: {
          'claimer_name': _nameCtrl.text.trim(),
          'claimer_phone': _phoneCtrl.text.trim(),
          'proof_answers': {
            'item_appearance': _appearanceCtrl.text.trim(),
            'lost_location': _lostLocationCtrl.text.trim(),
            'item_colors': _colorsCtrl.text.trim(),
            'ownership_evidence': _evidenceCtrl.text.trim(),
            if (_extraNotesCtrl.text.trim().isNotEmpty)
              'extra_notes': _extraNotesCtrl.text.trim(),
          },
        },
        options: Options(
          headers: {'Authorization': 'Bearer ${clientAuth.clientToken}'},
        ),
      );

      if (!mounted) return;
      setState(() {
        _claimId = res.data?['claim_id'] as int?;
        _citizenClaimStatus = (res.data?['claim_status']?.toString() ?? 'PENDING')
            .toUpperCase();
        _nextStatus = 'CLAIM_REVIEW_PENDING';
        _step = _finalStepIndex;
      });
    } on DioException catch (e) {
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Claim failed')
          : 'Claim failed';
      if (mounted) setState(() => _errorMsg = msg.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openCitizenChatFromDialog() async {
    final api = context.read<ApiService>();
    final clientAuth = getClientAuth(api);
    if (!clientAuth.isLoggedIn) {
      if (!mounted) return;
      final loggedIn = await showClientAuthDialog(
        context,
        message: 'Log in to open the chat with this finder.',
      );
      if (!loggedIn || !mounted) return;
    }

    final caseId = widget.item['id'] as int;
    final title =
        (widget.item['title']?.toString().trim().isNotEmpty ?? false)
            ? widget.item['title'].toString()
            : (widget.item['item_type']?.toString() ?? 'Item');
    final holderLoc = widget.item['holder_location_text'] as String?;
    final rootContext = Navigator.of(context, rootNavigator: true).context;
    if (mounted) {
      Navigator.pop(context);
    }
    await Future<void>.delayed(Duration.zero);
    if (!rootContext.mounted) return;
    await showFloatingChatWindow(
      rootContext,
      caseId: caseId,
      caseTitle: title,
      holderLocationText: holderLoc,
      isMyItem: false,
      initialCaseStatus: widget.item['status'] as String?,
    );
  }

  Future<void> _verifyOtp() async {
    setState(() => _errorMsg = null);
    setState(() => _busy = true);
    try {
      final res = await context
          .read<AuthController>()
          .apiService
          .client
          .post<Map<String, dynamic>>(
            '/public/otp/verify',
            data: {'claim_id': _claimId, 'code': _otpCtrl.text.trim()},
          );
      _nextStatus = res.data?['next_status']?.toString();
      setState(() => _step = 3);
    } on DioException catch (e) {
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'OTP failed')
          : 'OTP failed';
      if (mounted) setState(() => _errorMsg = msg.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final compact = screenWidth < 420;
    final otpStep = _requiresOtp ? 2 : -1;
    final nextStep = _finalStepIndex;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 24,
        vertical: compact ? 12 : 24,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(compact ? 16 : 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s['claimDialog_title']!,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 12),
                // Step indicator
                _buildStepIndicator(),
                const SizedBox(height: 18),
                // Step content
                if (_step == 0) _buildStep0(),
                if (_step == 1) _buildStep1(),
                if (_step == otpStep) _buildStep2(),
                if (_step == nextStep) _buildStep3(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepIndicator() {
    final steps = _isCitizenHostedGeneralCase
        ? const ['Case Details', 'Claim Form', 'Claim Status']
        : _requiresOtp
        ? [
            s['claimDialog_title']!,
            s['claimForm_title']!,
            s['otpTitle']!,
            s['nextStep']!,
          ]
        : [s['claimDialog_title']!, s['claimForm_title']!, s['nextStep']!];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: steps.asMap().entries.map((e) {
          final active = e.key == _step;
          final done = e.key < _step;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 78,
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: done
                          ? AppColors.success
                          : (active ? AppColors.primary : Colors.grey[300]),
                      child: done
                          ? const Icon(
                              Icons.check,
                              size: 14,
                              color: Colors.white,
                            )
                          : Text(
                              '${e.key + 1}',
                              style: TextStyle(
                                color: active ? Colors.white : Colors.grey[600],
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      e.value,
                      style: TextStyle(
                        fontSize: 9,
                        color: active ? AppColors.primary : Colors.grey[500],
                        fontWeight: active
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (e.key < steps.length - 1)
                Container(
                  height: 2,
                  width: 16,
                  color: e.key < _step ? AppColors.success : Colors.grey[300],
                ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStep0() {
    final item = widget.item;
    final title = (item['title']?.toString().trim().isNotEmpty ?? false)
        ? item['title'].toString().trim()
        : _displayItemType(item['item_type']?.toString());
    final description = item['description']?.toString().trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_photoUrl.isNotEmpty) ...[
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _showPhotoPreviewDialog,
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    _photoUrl,
                    height: 170,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (ctx, e, s) => const SizedBox.shrink(),
                  ),
                ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withAlpha(150),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.zoom_in,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          s['tapToEnlarge']!,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        _infoRow(
          Icons.tag,
          '${s['claimDialog_subtitle']!}: ${item['reference_code']}',
        ),
        _infoRow(
          _isSensitive
              ? _PublicPortalState._iconForType(item['item_type'] ?? '')
              : Icons.inventory_2_outlined,
          '${s['itemMeta']!}: $title',
        ),
        _infoRow(
          Icons.category,
          '${s['typeMeta']!}: ${item['item_type'].toString().toLowerCase().replaceAll('_', ' ')}',
        ),
        if (description.isNotEmpty)
          _infoRow(
            Icons.description_outlined,
            '${s['descriptionMeta']!}: $description',
          ),
        if (_isSensitive &&
            (item['document_number']?.toString().isNotEmpty ?? false))
          _infoRow(
            Icons.badge_outlined,
            '${s['documentMeta']!}: ${item['document_number']}',
          ),
        _infoRow(
          Icons.location_on,
          '${s['locationMeta']!}: ${item['district']}, ${item['sector']}',
        ),
        if ((item['pickup_point_name']?.toString().isNotEmpty ?? false))
          _infoRow(
            Icons.storefront_outlined,
            '${s['submittedToMeta']!}: ${item['pickup_point_name']}',
          ),
        _infoRow(
          Icons.info_outline,
          '${s['statusMeta']!}: ${_publicStatusLabel(item['status']?.toString())}',
        ),
        _infoRow(
          Icons.calendar_today,
          '${s['foundMeta']!}: ${item['found_date'] ?? '–'}',
        ),
        const SizedBox(height: 20),
        _buildStep0Cta(),
      ],
    );
  }

  Widget _buildStep0Cta() {
    final isCitizenPosted = widget.item['posted_by_client_id'] != null;

    if (!_isSensitive && isCitizenPosted) {
      final claimStatus = (_citizenClaimStatus ?? '').toUpperCase();
      final isApproved = claimStatus == 'APPROVED';
      final isPending = claimStatus == 'PENDING';
      final isRejected = claimStatus == 'REJECTED';

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lightBlueFill,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.fact_check_outlined, color: AppColors.primary, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Claim first with clear ownership details. The finder reviews claimants and unlocks chat only for approved claims.',
                    style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          if (_citizenClaimLoading) ...[
            const SizedBox(height: 12),
            const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (isApproved) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.success.withAlpha(18),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.success.withAlpha(90)),
              ),
              child: const Text(
                'Your claim was approved. You can now chat with the finder.',
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _openCitizenChatFromDialog,
              icon: const Icon(Icons.chat, size: 18),
              label: const Text(
                'Open Chat with Finder',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ] else if (isPending) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.accent.withAlpha(22),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.accent.withAlpha(90)),
              ),
              child: const Text(
                'Your claim is waiting for host review. Chat will unlock after approval.',
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _loadCitizenClaimStatus,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Refresh Claim Status'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ] else if (isRejected) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.danger.withAlpha(12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.danger.withAlpha(90)),
              ),
              child: const Text(
                'Your previous claim was rejected. You can submit a clearer claim.',
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _goToClaimStep,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: const Color(0xFF1C2B36),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text(
                'Submit New Claim',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ] else ...[
            ElevatedButton(
              onPressed: () async {
                final ready = await _ensureCitizenLogin();
                if (!ready || !mounted) return;
                _goToClaimStep();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: const Color(0xFF1C2B36),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text(
                'Claim This Item',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ],
        ],
      );
    }

    // Sensitive item or non-citizen-posted — standard claim flow
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isSensitive)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.danger.withAlpha(12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.danger.withAlpha(60)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.security, color: AppColors.danger, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'This is a sensitive document held at a district office or police station. Complete the claim form to verify ownership and arrange collection.',
                    style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        if (_isSensitive) const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _goToClaimStep,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: const Color(0xFF1C2B36),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: Text(
            s['claimDialog_cta']!,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ),
      ],
    );
  }

  Widget _buildStep1() {
    final submitLabel = _isCitizenHostedGeneralCase
        ? 'Submit Claim for Review'
        : (_requiresOtp ? s['claimForm_submit']! : s['submitClaim']!);
    final claimHint = _isCitizenHostedGeneralCase
        ? 'Give enough detail so the finder can verify you before chat is unlocked.'
        : (_requiresOtp
              ? s['claimForm_hint']!
              : (_isSensitive
                    ? s['claimForm_sensitiveHint']!
                    : (s['claimForm_hint_general'] ?? s['claimForm_hint']!)));
    final collectionRules = _collectionRules;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          claimHint,
          style: TextStyle(color: Colors.grey[600], fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 16),
        _field(s['claimForm_name']!, _nameCtrl),
        if (_isCitizenHostedGeneralCase) ...[
          const SizedBox(height: 12),
          _field(s['claimForm_phone']!, _phoneCtrl, type: TextInputType.phone),
          const SizedBox(height: 12),
          TextField(
            controller: _appearanceCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'How did the item look?',
              hintText: 'Shape, brand, size, special marks',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _lostLocationCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Where did you lose it?',
              hintText: 'District, sector, road, place, date context',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _colorsCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Colors and visual details',
              hintText: 'Main color, secondary color, patterns',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _evidenceCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Ownership evidence',
              hintText: 'What only the true owner should know',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _extraNotesCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'More details (optional)',
            ),
          ),
          const SizedBox(height: 12),
        ] else if (!_isSensitive) ...[
          const SizedBox(height: 12),
          _field(s['claimForm_phone']!, _phoneCtrl, type: TextInputType.phone),
          const SizedBox(height: 12),
          TextField(
            controller: _proofCtrl,
            maxLines: 3,
            decoration: InputDecoration(labelText: s['claimForm_proof']!),
          ),
          const SizedBox(height: 12),
        ] else ...[
          const SizedBox(height: 12),
          _field(
            _documentFieldLabel(),
            _documentCtrl,
            type: collectionRules.documentKeyboardType,
            inputFormatters: collectionRules.documentInputFormatters,
            maxLength: collectionRules.documentNumberMaxLength,
          ),
          const SizedBox(height: 12),
          if (_itemType == 'PASSPORT' &&
              collectionRules.requiresPassportExpiry) ...[
            _field('Passport Expiry Date (YYYY-MM-DD)', _passportExpiryCtrl),
            const SizedBox(height: 12),
          ],
          if (_itemType == 'BANK_CARD' &&
              collectionRules.requiresBankAccountNumber) ...[
            _field(
              'Bank Number on Card',
              _bankAccountCtrl,
              maxLength: collectionRules.bankAccountNumberMaxLength,
            ),
            const SizedBox(height: 12),
          ],
          if (_itemType == 'DRIVING_LICENCE' &&
              collectionRules.requiresDrivingCategories) ...[
            const Text(
              'Licence Categories',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['A', 'B', 'C', 'D', 'E', 'F'].map((category) {
                final selected = _drivingCategories.contains(category);
                return FilterChip(
                  selected: selected,
                  label: Text(category),
                  onSelected: (value) {
                    setState(() {
                      if (value) {
                        _drivingCategories.add(category);
                      } else {
                        _drivingCategories.remove(category);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
        ],
        if (_errorMsg != null)
          Text(
            _errorMsg!,
            style: const TextStyle(
              color: Colors.red,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _step = 0),
                  child: Text(s['back']!),
                ),
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: _busy ? null : _submitClaim,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: const Color(0xFF1C2B36),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(submitLabel, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s['otpHint']!,
          style: TextStyle(color: Colors.grey[600], fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 16),
        _field(s['otpField']!, _otpCtrl, type: TextInputType.number),
        const SizedBox(height: 12),
        if (_errorMsg != null)
          Text(
            _errorMsg!,
            style: const TextStyle(
              color: Colors.red,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _step = 1),
                  child: Text(s['back']!),
                ),
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: _busy ? null : _verifyOtp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: const Color(0xFF1C2B36),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(s['otpVerify']!, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep3() {
    if (_isCitizenHostedGeneralCase) {
      final status = (_citizenClaimStatus ?? '').toUpperCase();
      final approved = status == 'APPROVED';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Icon(
              approved ? Icons.chat_bubble_outline : Icons.hourglass_top,
              color: approved ? AppColors.success : AppColors.accent,
              size: 72,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              approved ? 'Claim Approved' : 'Claim Submitted',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: approved ? AppColors.success : AppColors.primary,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            approved
                ? 'The finder approved your claim. You can now continue in chat for verification and handover planning.'
                : 'Your claim details were sent to the finder. They will review your description and approve chat if your claim is credible.',
            style: TextStyle(color: Colors.grey[700], height: 1.5),
          ),
          const SizedBox(height: 14),
          if (approved) ...[
            ElevatedButton.icon(
              onPressed: _openCitizenChatFromDialog,
              icon: const Icon(Icons.chat, size: 18),
              label: const Text('Open Chat with Finder'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            const SizedBox(height: 8),
          ] else ...[
            OutlinedButton.icon(
              onPressed: _loadCitizenClaimStatus,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Refresh Claim Status'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            const SizedBox(height: 8),
          ],
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: Text(s['done']!),
          ),
        ],
      );
    }

    final isEscalated = _nextStatus == 'ESCALATED';
    final isPickupReady = _nextStatus == 'READY_FOR_PICKUP';
    final pickup = widget.item['pickup_point_name'] ?? 'Assigned service desk';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Icon(
            isEscalated
                ? Icons.policy_outlined
                : (isPickupReady
                      ? Icons.check_circle
                      : Icons.fact_check_outlined),
            color: isEscalated ? Colors.orange : AppColors.success,
            size: 72,
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            isEscalated
                ? s['reviewTitle']!
                : (isPickupReady ? s['successTitle']! : s['verifyTitle']!),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isEscalated ? Colors.orange : AppColors.success,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          isEscalated
              ? s['reviewBody']!
              : (isPickupReady ? s['successBody']! : s['verifyBody']!),
          style: TextStyle(color: Colors.grey[700]),
        ),
        const SizedBox(height: 8),
        if (!isEscalated && isPickupReady) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.lightBlueFill,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _infoRow(
                  Icons.location_on,
                  '${widget.item['district']}, ${widget.item['sector']}',
                ),
                _infoRow(Icons.business, pickup),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            s['pickupNote']!,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontStyle: FontStyle.italic,
            ),
          ),
        ] else if (!isEscalated)
          Text(
            s['verifyNote']!,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontStyle: FontStyle.italic,
            ),
          )
        else
          Text(
            s['reviewNote']!,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontStyle: FontStyle.italic,
            ),
          ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          child: Text(s['done']!),
        ),
      ],
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl, {
    TextInputType type = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: type,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      decoration: InputDecoration(labelText: label),
    );
  }

  String _documentFieldLabel() {
    switch (_itemType) {
      case 'NATIONAL_ID':
        return 'National ID Number';
      case 'PASSPORT':
        return 'Passport Number';
      case 'DRIVING_LICENCE':
        return 'Driving Licence Number';
      case 'BANK_CARD':
        return 'Card Number';
      case 'STUDENT_CARD':
        return 'Student Card Number';
      default:
        return s['claimForm_doc']!;
    }
  }
}
