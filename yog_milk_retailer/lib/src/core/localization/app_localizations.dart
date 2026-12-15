import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'app_localizations_phrases.dart';

/// Trilingual Localization implementation for YOG MILK Retailer Application.
/// Fully supports English (en), Hindi (hi), and regional Marathi (mr) dairy terms.
class AppLocalizations {
  final Locale locale;

  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('en'));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('hi'),
    Locale('mr'),
  ];

  static final Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'app_title': 'YOG MILK',
      'tagline': 'Pure Dairy Wholesale & Retailer Management',
      'language_name': 'English',
      'home': 'Home',
      'catalog': 'Catalog',
      'orders': 'Orders',
      'invoices': 'Invoices',
      'profile': 'Profile',
      'ordering_open': 'Ordering Window Open',
      'ordering_closed': 'Ordering Window Closed',
      'window_closed_message':
          'The ordering window is closed. We’ll notify you when ordering opens again.',
      'next_opening_at': 'Next opening at',
      'debt_block_title': 'Pending Payment Restriction',
      'debt_block_desc':
          'New orders are paused because of an unpaid balance on a previous order. Once settled, ordering resumes immediately.',
      'view_order': 'View Order',
      'order_usual': 'Order Usual',
      'quick_add': 'Quick Add',
      'add_to_cart': 'Add to Cart',
      'crate': 'Crate',
      'crates': 'Crates',
      'loose_pkts': 'loose pkts',
      'total': 'Total',
      'place_order': 'Place Order',
      'status_placed': 'Placed',
      'status_confirmed': 'Confirmed',
      'status_processing': 'Processing',
      'status_out_for_delivery': 'Out For Delivery',
      'status_delivered': 'Delivered',
      'status_cancelled': 'Cancelled',
      'status_pending': 'Pending',
      'status_paid': 'Paid',
      'cow_milk': 'Cow Milk',
      'buffalo_milk': 'Buffalo Milk',
      'curd_taak': 'Curd & Taak',
      'paneer_butter': 'Paneer & Butter',
      'artisanal_ghee': 'Pure Desi Ghee',
      'cart': 'Cart',
      'your_basket': 'Your Morning Basket',
      'items_reserved': 'items in basket',
      'items_subtotal': 'Items Total',
      'dawn_delivery': 'Morning Delivery',
      'free': 'FREE',
      'packaging_coldchain': 'Chilled Packing',
      'total_to_pay': 'Total to Pay',
      'checkout': 'Go to Checkout',
      'empty_cart_title': 'Your Basket is Empty',
      'empty_cart_desc': 'Add fresh milk, curd, and desi ghee for tomorrow morning delivery.',
      'browse_catalog': 'Browse Products',
      'reorder_review_title': 'Check Past Order',
      'add_items_to_cart': 'Add available items to cart',
      'clear_cart': 'Clear Basket',
      'search_placeholder': 'Search milk, ghee, taak, paneer...',
      'out_of_stock': 'Out of Stock',
      'purity_guarantee': 'Pure & Fresh',
      'non_gst_notice': 'Non-GST Farm Bill',
      'add_more_items': 'Add more items from Dairy Shop',
      'delivery_destination': 'Delivery Address',
      'account': 'Account',
      'account_settings': 'Account & Settings',
      'my_purchases': 'My Orders Summary',
      'purchases_analytics': 'Order Summary',
      'monthly_purchases': 'Monthly Order Summary',
      'top_staples': 'Most Ordered Items',
      'settlement_ratio': 'Paid Orders',
      'weekly_spend_rhythm': 'Weekly Spend',
      'orders_finance': 'Orders & Payments',
      'payments_ledger': 'Payments',
      'delivery_addresses': 'Delivery Addresses',
      'business_info': 'Shop & FSSAI Details',
      'preferences_settings': 'Settings',
      'language_select': 'Language / भाषा / निवडा',
      'dawn_alerts': 'Morning Delivery Alerts',
      'order_window_alert': 'Alert when ordering opens (7:00 AM)',
      'care_governance': 'Help & Info',
      'help_support': 'Help & Support',
      'about_yog_milk': 'About Yog Milk',
      'legal_policies': 'Terms & Privacy',
      'sign_out': 'Sign Out',
      'active_status': 'Active',
      'customer_id': 'Customer ID',
      'morning_drop': 'Morning 5:30 AM',
      'add_new_address': 'Add New Address',
      'edit_address': 'Edit Address',
      'set_as_default': 'Set as Default Drop Point',
      'address_title': 'Address Label (e.g. Main Booth)',
      'street_address': 'Street & Shop Number',
      'area_landmark': 'Area & Landmark',
      'pincode': 'Pincode',
      'contact_person': 'Contact Person',
      'contact_phone': 'Contact Phone',
      'save_address': 'Save Address',
      'fssai_lic_number': 'FSSAI License No.',
      'tax_exemption_title': 'Non-GST Agricultural Exemption',
      'tax_exemption_desc': 'Yog Milk provides 100% pure farm-fresh agricultural dairy produce, exempt from GST under Indian commercial provisions.',
      'account_on_hold_badge': 'Account On Hold',
      'account_paused_headline': 'Account Temporarily Paused',
      'account_paused_desc': 'A peaceful pause to ensure Vedic milk authenticity and uninterrupted doorstep drops.',
      'status_details': 'Status Details',
      'contact_whatsapp': 'Contact Support on WhatsApp',
      'call_operations': 'Call Operations Team (9 AM - 6 PM)',
      'view_past_invoices': 'View Past Invoices & History',
      'mid_checkout_closed_title': "The ordering window is closed. We'll notify you when ordering opens again.",
      'saved_cart_msg': 'We have saved your Morning Basket items.',
      'next_ordering_window': 'Next Ordering Window',
      'notify_when_opens': 'Notify me when ordering opens',
      'view_saved_cart': 'View Saved Cart',
      'back_to_home': 'Back to Home',
      'login_welcome_heading': 'Welcome to Yog Milk',
      'login_welcome_subtitle': 'Your trusted dairy business ordering partner.',
      'mobile_number_label': 'Mobile Number',
      'enter_mobile_hint': 'Enter your mobile number',
      'continue_btn': 'Continue',
      'sms_otp_notice': "We'll send you a verification code to confirm your mobile number.",
      'invalid_mobile_error': 'Please enter a valid 10-digit Indian mobile number',
      'terms_privacy_notice': 'By continuing, you agree to YOG MILK B2B Terms of Supply, Privacy Policy, and Non-GST Commercial Invoicing terms.',
      'verify_number_heading': 'Verify your number',
      'otp_sent_prefix': 'Enter the 6-digit verification code sent to',
      'verify_otp_btn': 'Verify & Continue',
      'resend_otp_btn': 'Resend OTP',
      'resend_in_prefix': 'Resend code in',
      'change_mobile_number': 'Change mobile number',
      'invalid_otp_error': 'Incorrect 6-digit verification code. Please try again.',
      'expired_otp_error': 'This verification code has expired. Please request a new OTP.',
      'checking_retailer_profile': 'Verifying retailer account...',
      'reg_step_owner': 'Owner Info',
      'reg_step_business': 'Business',
      'reg_step_address': 'Address',
      'reg_step_review': 'Review',
      'reg_same_as_shop': 'Delivery address is same as shop address',
      'reg_next_btn': 'Next Step',
      'reg_back_btn': 'Back',
      'reg_submit_btn': 'Submit for Verification',
      'status_rejected_badge': 'Not Approved',
      'status_rejected_title': 'Registration Not Approved',
      'status_rejected_desc': 'Your shop registration was not approved by the YOG MILK team.',
      'status_suspended_badge': 'Account Paused',
      'status_suspended_title': 'Account Paused',
      'status_suspended_desc': 'Ordering is paused for now while our team checks your account.',
      'status_deactivated_badge': 'Account Closed',
      'status_deactivated_title': 'Shop Account Closed',
      'status_deactivated_desc': 'This shop account is inactive. Contact support to reopen it.',
      'sign_out_use_another': 'Sign Out & Use Another Number',
      'invoice_number': 'Invoice Number',
      'invoice_date': 'Invoice Date',
      'order_number': 'Order Number',
      'invoice_total': 'Invoice Total',
      'amount_paid': 'Amount Paid',
      'outstanding_balance': 'Outstanding Balance',
      'product': 'Product',
      'quantity': 'Quantity',
      'unit_price': 'Unit Price',
      'subtotal': 'Subtotal',
      'delivery_charges': 'Delivery Charges',
      'payment_status': 'Payment Status',
      'download_pdf': 'Download PDF',
      'preview_invoice': 'Preview Invoice',
      'share_invoice': 'Share Invoice',
      'no_invoices_found': 'No Invoices Found',
      'invoice_unavailable': 'Invoice Unavailable',
      'something_went_wrong': 'Something Went Wrong',
      'retry': 'Retry',
      'view_invoice': 'View Invoice',
      'non_gst_commercial_invoice': 'Commercial Invoice (Non-GST)',
      'pdf_available': 'PDF Available',
      'pdf_on_demand': 'On-Demand PDF',
    },
    'hi': {
      'app_title': 'योग मिल्क',
      'tagline': 'शुद्ध डेयरी थोक एवं विक्रेता प्रबंधन',
      'language_name': 'हिंदी',
      'home': 'होम',
      'catalog': 'कैटलॉग',
      'orders': 'ऑर्डर',
      'invoices': 'बिल / इनवॉइस',
      'profile': 'प्रोफ़ाइल',
      'ordering_open': 'ऑर्डरिंग विंडो खुली है',
      'ordering_closed': 'ऑर्डरिंग विंडो बंद है',
      'window_closed_message':
          'ऑर्डर विंडो बंद है। जब ऑर्डर फिर से खुलेगा हम आपको सूचित करेंगे।',
      'next_opening_at': 'अगला समय',
      'debt_block_title': 'बकाया भुगतान प्रतिबंध',
      'debt_block_desc':
          'पिछले ऑर्डर का भुगतान लंबित होने के कारण नया ऑर्डर रुका हुआ है। भुगतान होते ही ऑर्डर शुरू हो जाएगा।',
      'view_order': 'ऑर्डर देखें',
      'order_usual': 'रोज़ का ऑर्डर',
      'quick_add': 'त्वरित जोड़ें',
      'add_to_cart': 'कार्ट में जोड़ें',
      'crate': 'क्रेट',
      'crates': 'क्रेट',
      'loose_pkts': 'खुले पैकेट',
      'total': 'कुल योग',
      'place_order': 'ऑर्डर दर्ज करें',
      'status_placed': 'दर्ज किया गया',
      'status_confirmed': 'स्वीकृत',
      'status_processing': 'तैयारी में',
      'status_out_for_delivery': 'वितरण हेतु रवाना',
      'status_delivered': 'पहुंचा दिया गया',
      'status_cancelled': 'रद्द किया गया',
      'status_pending': 'लंबित',
      'status_paid': 'भुगतान पूर्ण',
      'cow_milk': 'गाय का दूध',
      'buffalo_milk': 'भैंस का दूध',
      'curd_taak': 'दही और छाछ (ताक)',
      'paneer_butter': 'पनीर और मक्खन',
      'artisanal_ghee': 'शुद्ध देसी घी',
      'cart': 'कार्ट',
      'your_basket': 'आपकी सुबह की टोकरी',
      'items_reserved': 'आइटम आरक्षित',
      'items_subtotal': 'सामग्री उप-योग',
      'dawn_delivery': 'भोर की डिलीवरी',
      'free': 'मुफ्त',
      'packaging_coldchain': 'पैकेजिंग और कोल्ड-चेन',
      'total_to_pay': 'कुल देय राशि',
      'checkout': 'चेकआउट करें',
      'empty_cart_title': 'आपकी टोकरी खाली है',
      'empty_cart_desc': 'कल सुबह की ताजा डिलीवरी के लिए दूध के पाउच, दही और घी जोड़ें।',
      'browse_catalog': 'डेयरी कैटलॉग देखें',
      'reorder_review_title': 'पिछले ऑर्डर की समीक्षा',
      'add_items_to_cart': 'उपलब्ध आइटम कार्ट में जोड़ें',
      'clear_cart': 'टोकरी खाली करें',
      'search_placeholder': 'दूध, घी, छाछ, पनीर खोजें...',
      'out_of_stock': 'स्टॉक समाप्त',
      'purity_guarantee': 'शुद्धता की गारंटी',
      'non_gst_notice': 'व्यावसायिक गैर-जीएसटी कृषि बिल',
      'add_more_items': 'डेयरी शॉप से ​​और आइटम जोड़ें',
      'delivery_destination': 'डिलीवरी गंतव्य',
      'account': 'खाता',
      'account_settings': 'खाता और सेटिंग्स',
      'my_purchases': 'मेरी खरीदारी',
      'purchases_analytics': 'खरीद विश्लेषण',
      'monthly_purchases': 'मासिक खरीद समीक्षा',
      'top_staples': 'नियमित डेयरी बास्केट',
      'settlement_ratio': 'भुगतान निपटान अनुपात',
      'weekly_spend_rhythm': 'साप्ताहिक खर्च लय',
      'orders_finance': 'ऑर्डर और वित्त',
      'payments_ledger': 'भुगतान एवं बहीखाता',
      'delivery_addresses': 'वितरण पते एवं ड्रॉप पॉइंट',
      'business_info': 'व्यवसाय एवं FSSAI जानकारी',
      'preferences_settings': 'प्राथमिकताएं एवं सेटिंग्स',
      'language_select': 'भाषा / Language / निवडा',
      'dawn_alerts': 'भोर डिलीवरी सूचनाएं',
      'order_window_alert': 'ऑर्डर विंडो खुलने की सूचना (सुबह 7:00 बजे)',
      'care_governance': 'सहायता एवं नीतियां',
      'help_support': 'सहायता एवं संपर्क',
      'about_yog_milk': 'योग मिल्क के बारे में',
      'legal_policies': 'कानूनी एवं शुद्धता नीतियां',
      'sign_out': 'लॉग आउट',
      'active_status': 'सक्रिय',
      'customer_id': 'ग्राहक आईडी',
      'morning_drop': 'प्रातः 5:30 बजे',
      'add_new_address': 'नया पता जोड़ें',
      'edit_address': 'पता बदलें',
      'set_as_default': 'डिफ़ॉल्ट ड्रॉप पॉइंट बनाएं',
      'address_title': 'पता का नाम (उदा. मुख्य बूथ)',
      'street_address': 'दुकान संख्या एवं सड़क',
      'area_landmark': 'क्षेत्र एवं लैंडमार्क',
      'pincode': 'पिनकोड',
      'contact_person': 'संपर्क व्यक्ति',
      'contact_phone': 'मोबाइल नंबर',
      'save_address': 'पता सहेजें',
      'fssai_lic_number': 'FSSAI लाइसेंस नंबर',
      'tax_exemption_title': 'गैर-जीएसटी कृषि छूट',
      'tax_exemption_desc': 'योग मिल्क 100% शुद्ध ताज़ा कृषि डेयरी उत्पाद प्रदान करता है, जो भारतीय वाणिज्यिक प्रावधानों के तहत जीएसटी से मुक्त हैं।',
      'account_on_hold_badge': 'खाता रुका हुआ है',
      'account_paused_headline': 'खाता अस्थायी रूप से रुका हुआ है',
      'account_paused_desc': 'वैदिक दूध शुद्धता और निर्बाध प्रातः डिलीवरी सुनिश्चित करने के लिए एक शांतिपूर्ण विराम।',
      'status_details': 'स्थिति विवरण',
      'contact_whatsapp': 'व्हाट्सएप पर सहायता संपर्क करें',
      'call_operations': 'ऑपरेशन्स टीम को कॉल करें (सुबह 9 - शाम 6)',
      'view_past_invoices': 'मागील बिल एवं इतिहास देखें',
      'mid_checkout_closed_title': 'ऑर्डरिंग विंडो बंद हो गई है। जब यह दोबारा खुलेगी, हम आपको सूचित करेंगे।',
      'saved_cart_msg': 'हमने आपकी मॉर्निंग बास्केट की वस्तुओं को सुरक्षित रखा है।',
      'next_ordering_window': 'अगली ऑर्डरिंग विंडो',
      'notify_when_opens': 'खुलने पर मुझे सूचित करें',
      'view_saved_cart': 'सुरक्षित कार्ट देखें',
      'back_to_home': 'होम पर वापस जाएं',
      'login_welcome_heading': 'योग मिल्क में आपका स्वागत है',
      'login_welcome_subtitle': 'आपका विश्वसनीय डेयरी व्यवसाय ऑर्डरिंग भागीदार।',
      'mobile_number_label': 'मोबाइल नंबर',
      'enter_mobile_hint': 'अपना मोबाइल नंबर दर्ज करें',
      'continue_btn': 'आगे बढ़ें',
      'sms_otp_notice': 'हम आपके मोबाइल नंबर की पुष्टि के लिए एक सत्यापन कोड भेजेंगे।',
      'invalid_mobile_error': 'कृपया मान्य 10 अंकों का भारतीय मोबाइल नंबर दर्ज करें',
      'terms_privacy_notice': 'आगे बढ़कर, आप योग मिल्क B2B आपूर्ति शर्तों, गोपनीयता नीति और गैर-जीएसटी बिलिंग नियमों से सहमत होते हैं।',
      'verify_number_heading': 'अपना नंबर सत्यापित करें',
      'otp_sent_prefix': 'भेजा गया 6-अंकीय सत्यापन कोड दर्ज करें:',
      'verify_otp_btn': 'सत्यापित करें और आगे बढ़ें',
      'resend_otp_btn': 'OTP पुनः भेजें',
      'resend_in_prefix': 'पुनः भेजने का समय',
      'change_mobile_number': 'मोबाइल नंबर बदलें',
      'invalid_otp_error': 'गलत 6-अंकीय सत्यापन कोड। कृपया पुनः प्रयास करें।',
      'expired_otp_error': 'यह सत्यापन कोड समाप्त हो गया है। कृपया नया OTP मंगवाएं।',
      'checking_retailer_profile': 'रिटेलर खाता सत्यापित किया जा रहा है...',
      'reg_step_owner': 'मालिक विवरण',
      'reg_step_business': 'व्यवसाय',
      'reg_step_address': 'पता',
      'reg_step_review': 'समीक्षा',
      'reg_same_as_shop': 'डिलीवरी पता दुकान के पते के समान है',
      'reg_next_btn': 'अगला चरण',
      'reg_back_btn': 'पीछे',
      'reg_submit_btn': 'सत्यापन के लिए सबमिट करें',
      'status_rejected_badge': 'आवेदन अस्वीकृत',
      'status_rejected_title': 'पंजीकरण स्वीकृत नहीं हुआ',
      'status_rejected_desc': 'योग मिल्क ऑपरेशंस द्वारा आपका रिटेलर पंजीकरण आवेदन स्वीकृत नहीं किया गया है।',
      'status_suspended_badge': 'खाता निलंबित',
      'status_suspended_title': 'खाता अस्थायी रूप से निलंबित',
      'status_suspended_desc': 'ऑपरेशनल समीक्षा पूर्ण होने तक ऑर्डरिंग सेवा अस्थायी रूप से प्रतिबंधित है।',
      'status_deactivated_badge': 'खाता निष्क्रिय',
      'status_deactivated_title': 'रिटेलर खाता निष्क्रिय है',
      'status_deactivated_desc': 'यह डेयरी बूथ खाता वर्तमान में निष्क्रिय है। पुनः सक्रिय करने के लिए संपर्क करें।',
      'sign_out_use_another': 'लॉग आउट करें और दूसरा नंबर उपयोग करें',
      'invoice_number': 'बिल क्रमांक',
      'invoice_date': 'बिल दिनांक',
      'order_number': 'ऑर्डर क्रमांक',
      'invoice_total': 'कुल बिल राशि',
      'amount_paid': 'भुगतान की गई राशि',
      'outstanding_balance': 'बकाया राशि',
      'product': 'उत्पाद',
      'quantity': 'मात्रा',
      'unit_price': 'इकाई मूल्य',
      'subtotal': 'उप-योग',
      'delivery_charges': 'डिलीवरी शुल्क',
      'payment_status': 'भुगतान स्थिति',
      'download_pdf': 'पीडीएफ डाउनलोड करें',
      'preview_invoice': 'बिल पूर्वावलोकन',
      'share_invoice': 'बिल साझा करें',
      'no_invoices_found': 'कोई बिल नहीं मिला',
      'invoice_unavailable': 'बिल उपलब्ध नहीं है',
      'something_went_wrong': 'कुछ गलत हो गया',
      'retry': 'पुनः प्रयास करें',
      'view_invoice': 'बिल देखें',
      'non_gst_commercial_invoice': 'वाणिज्यिक बिल (नॉन-जीएसटी)',
      'pdf_available': 'पीडीएफ उपलब्ध',
      'pdf_on_demand': 'ऑन-डिमांड पीडीएफ',
    },
    'mr': {
      'app_title': 'योग मिल्क',
      'tagline': 'शुद्ध डेअरी घाऊक व किरकोळ विक्रेता व्यवस्थापन',
      'language_name': 'मराठी',
      'home': 'मुख्यपृष्ठ',
      'catalog': 'कॅटलॉग',
      'orders': 'ऑर्डर्स',
      'invoices': 'बिल / चलन',
      'profile': 'प्रोफाइल',
      'ordering_open': 'ऑर्डरिंग विंडो सुरू आहे',
      'ordering_closed': 'ऑर्डरिंग विंडो बंद आहे',
      'window_closed_message':
          'ऑर्डर विंडो बंद आहे. पुन्हा सुरू झाल्यावर आम्ही आपल्याला कळवू.',
      'next_opening_at': 'पुढील वेळ',
      'debt_block_title': 'थकबाकी पेमेंट निर्बंध',
      'debt_block_desc':
          'मागील ऑर्डरचे बिल प्रलंबित असल्याने नवीन ऑर्डर तात्पुरती थांबवली आहे. खात्यात रक्कम जमा होताच ऑर्डर सुरू होईल.',
      'view_order': 'ऑर्डर पहा',
      'order_usual': 'नेहमीची ऑर्डर',
      'quick_add': 'जलद जोडा',
      'add_to_cart': 'कार्टमध्ये जोडा',
      'crate': 'क्रेट',
      'crates': 'क्रेट्स',
      'loose_pkts': 'सुटे पाकीट',
      'total': 'एकूण',
      'place_order': 'ऑर्डर नोंदवा',
      'status_placed': 'नोंदवली',
      'status_confirmed': 'निश्चित',
      'status_processing': 'प्रक्रियेत',
      'status_out_for_delivery': 'डिलिव्हरीसाठी निघाली',
      'status_delivered': 'वितरित झाली',
      'status_cancelled': 'रद्द केली',
      'status_pending': 'प्रलंबित',
      'status_paid': 'पूर्ण भरले',
      'cow_milk': 'गाईचे दूध',
      'buffalo_milk': 'म्हशीचे दूध',
      'curd_taak': 'दही आणि ताक',
      'paneer_butter': 'पनीर आणि लोणी',
      'artisanal_ghee': 'शुद्ध साजूक तूप',
      'cart': 'कार्ट',
      'your_basket': 'तुमची सकाळची बास्केट',
      'items_reserved': 'वस्तू आरक्षित',
      'items_subtotal': 'वस्तूंची बेरीज',
      'dawn_delivery': 'पहाटेची डिलिव्हरी',
      'free': 'मोफत',
      'packaging_coldchain': 'पॅकेजिंग आणि कोल्ड-चेन',
      'total_to_pay': 'एकूण देय रक्कम',
      'checkout': 'ऑर्डर पुढे करा',
      'empty_cart_title': 'तुमची बास्केट रिकामी आहे',
      'empty_cart_desc': 'उद्याच्या पहाटेच्या डिलिव्हरीसाठी दुधाचे पाकीट, दही आणि तूप जोडा.',
      'browse_catalog': 'डेअरी कॅटलॉग पहा',
      'reorder_review_title': 'मागील ऑर्डर तपासा',
      'add_items_to_cart': 'उपलब्ध वस्तू कार्टमध्ये जोडा',
      'clear_cart': 'बास्केट रिकामी करा',
      'search_placeholder': 'दूध, तूप, ताक, पनीर शोधा...',
      'out_of_stock': 'साठा संपला',
      'purity_guarantee': 'शुद्धतेची खात्री',
      'non_gst_notice': 'व्यावसायिक विना-जीएसटी शेती बिल',
      'add_more_items': 'डेअरी शॉपमधून आणखी वस्तू जोडा',
      'delivery_destination': 'डिलिव्हरी पत्ता',
      'account': 'खाते',
      'account_settings': 'खाते आणि सेटिंग्ज',
      'my_purchases': 'माझी खरेदी',
      'purchases_analytics': 'खरेदी विश्लेषण',
      'monthly_purchases': 'मासिक खरेदी आढावा',
      'top_staples': 'नियमित डेअरी बास्केट',
      'settlement_ratio': 'पेमेंट सेटलमेंट प्रमाण',
      'weekly_spend_rhythm': 'साप्ताहिक खर्च लय',
      'orders_finance': 'ऑर्डर्स आणि वित्त',
      'payments_ledger': 'पेमेंट आणि लेजर',
      'delivery_addresses': 'डिलिव्हरी पत्ते आणि ड्रॉप पॉईंट',
      'business_info': 'व्यवसाय आणि FSSAI माहिती',
      'preferences_settings': 'प्राधान्ये आणि सेटिंग्ज',
      'language_select': 'भाषा / Language / निवडा',
      'dawn_alerts': 'पहाटेची डिलिव्हरी सूचना',
      'order_window_alert': 'ऑर्डर खिडकी उघडण्याची सूचना (सकाळी ७:००)',
      'care_governance': 'मदत आणि धोरणे',
      'help_support': 'मदत आणि ग्राहक सेवा',
      'about_yog_milk': 'योग मिल्क विषयी',
      'legal_policies': 'कायदेशीर आणि शुद्धता नियम',
      'sign_out': 'साइन आउट',
      'active_status': 'सक्रिय',
      'customer_id': 'ग्राहक आयडी',
      'morning_drop': 'पहाटे ५:३० वाजता',
      'add_new_address': 'नवीन पत्ता जोडा',
      'edit_address': 'पत्ता बदला',
      'set_as_default': 'प्राथमिक ड्रॉप पॉईंट करा',
      'address_title': 'पत्याचे नाव (उदा. मुख्य बूथ)',
      'street_address': 'दुकान क्रमांक आणि रस्ता',
      'area_landmark': 'परिसर आणि लँडमार्क',
      'pincode': 'पिनकोड',
      'contact_person': 'संपर्क व्यक्ती',
      'contact_phone': 'मोबाईल नंबर',
      'save_address': 'पत्ता जतन करा',
      'fssai_lic_number': 'FSSAI परवाना क्र.',
      'tax_exemption_title': 'विना-जीएसटी शेती उत्पादन सूट',
      'tax_exemption_desc': 'योग मिल्क १००% शुद्ध शेतातील ताजी कृषी डेअरी उत्पादने पुरवते, ज्यावर भारतीय कर कायद्यानुसार जीएसटी आकारला जात नाही.',
      'account_on_hold_badge': 'खाते तात्पुरते थांबवले आहे',
      'account_paused_headline': 'खाते तात्पुरते थांबवले आहे',
      'account_paused_desc': 'वैदिक दुधाची शुद्धता आणि अखंड सकाळची डिलिव्हरी सुनिश्चित करण्यासाठी तात्पुरती स्थगिती.',
      'status_details': 'सद्यस्थिती तपशील',
      'contact_whatsapp': 'व्हॉट्सॲपवर संपर्क साधा',
      'call_operations': 'ऑपरेशन्स टीमशी संपर्क साधा (सकाळी ९ ते संध्याकाळी ६)',
      'view_past_invoices': 'मागील बिले आणि इतिहास पहा',
      'mid_checkout_closed_title': 'ऑर्डरिंग विंडो बंद झाली आहे. ती पुन्हा उघडल्यावर आम्ही आपल्याला कळवू.',
      'saved_cart_msg': 'आम्ही तुमच्या सकाळच्या बास्केटमधील वस्तू सुरक्षित ठेवल्या आहेत.',
      'next_ordering_window': 'पुढील ऑर्डर खिडकी',
      'notify_when_opens': 'सुरू झाल्यावर मला कळवा',
      'view_saved_cart': 'जतन केलेली बास्केट पहा',
      'back_to_home': 'मुख्यपृष्ठावर परत जा',
      'login_welcome_heading': 'योग मिल्कमध्ये आपले स्वागत आहे',
      'login_welcome_subtitle': 'आपला विश्वासू डेअरी व्यवसाय ऑर्डरिंग भागीदार.',
      'mobile_number_label': 'मोबाईल नंबर',
      'enter_mobile_hint': 'तुमचा मोबाईल नंबर प्रविष्ट करा',
      'continue_btn': 'पुढे जा',
      'sms_otp_notice': 'तुमचा मोबाईल नंबर निश्चित करण्यासाठी आम्ही पडताळणी कोड पाठवू.',
      'invalid_mobile_error': 'कृपया वैध १०-अंकी भारतीय मोबाईल नंबर प्रविष्ट करा',
      'terms_privacy_notice': 'पुढे जाऊन, तुम्ही योग मिल्क B2B पुरवठा अटी, गोपनीयता धोरण आणि विना-जीएसटी बिलिंग नियमांशी सहमत आहात.',
      'verify_number_heading': 'तुमचा नंबर पडताळा',
      'otp_sent_prefix': 'पाठवलेला ६-अंकी पडताळणी कोड प्रविष्ट करा:',
      'verify_otp_btn': 'पडताळा आणि पुढे जा',
      'resend_otp_btn': 'OTP पुन्हा पाठवा',
      'resend_in_prefix': 'पुन्हा पाठवण्याची वेळ',
      'change_mobile_number': 'मोबाईल नंबर बदला',
      'invalid_otp_error': 'चुकीचा ६-अंकी पडताळणी कोड. कृपया पुन्हा प्रयत्न करा.',
      'expired_otp_error': 'हा पडताळणी कोड कालबाह्य झाला आहे. कृपया नवीन OTP मागवा.',
      'checking_retailer_profile': 'रिटेलर खाते तपासत आहे...',
      'reg_step_owner': 'मालक माहिती',
      'reg_step_business': 'व्यवसाय',
      'reg_step_address': 'पत्ता',
      'reg_step_review': 'तपासणी',
      'reg_same_as_shop': 'डिलिव्हरी पत्ता दुकानाच्या पत्त्यासारखाच आहे',
      'reg_next_btn': 'पुढील टप्पा',
      'reg_back_btn': 'मागे',
      'reg_submit_btn': 'पडताळणीसाठी सबमिट करा',
      'status_rejected_badge': 'अर्ज नाकारला',
      'status_rejected_title': 'नोंदणी मंजूर झाली नाही',
      'status_rejected_desc': 'योग मिल्क ऑपरेशन्सद्वारे तुमचा रिटेलर नोंदणी अर्ज मंजूर केला गेला नाही.',
      'status_suspended_badge': 'खाते निलंबित',
      'status_suspended_title': 'खाते तात्पुरते निलंबित',
      'status_suspended_desc': 'ऑपरेशनल तपासणी पूर्ण होईपर्यंत ऑर्डरिंग सेवा तात्पुरती बंद आहे.',
      'status_deactivated_badge': 'खाते बंद',
      'status_deactivated_title': 'रिटेलर खाते निष्क्रिय आहे',
      'status_deactivated_desc': 'हे डेअरी बूथ खाते सध्या निष्क्रिय आहे. पुन्हा सुरू करण्यासाठी संपर्क साधा.',
      'sign_out_use_another': 'साइन आउट करा आणि दुसरा नंबर वापरा',
      'invoice_number': 'बिल क्रमांक',
      'invoice_date': 'बिल दिनांक',
      'order_number': 'ऑर्डर क्रमांक',
      'invoice_total': 'एकूण बिल रक्कम',
      'amount_paid': 'भरलेली रक्कम',
      'outstanding_balance': 'बाकी रक्कम',
      'product': 'उत्पादन',
      'quantity': 'प्रमाण',
      'unit_price': 'युनिट दर',
      'subtotal': 'उप-एकूण',
      'delivery_charges': 'डिलिव्हरी शुल्क',
      'payment_status': 'पेमेंट स्थिती',
      'download_pdf': 'पीडीएफ डाउनलोड करा',
      'preview_invoice': 'बिल प्रिव्ह्यू',
      'share_invoice': 'बिल शेअर करा',
      'no_invoices_found': 'कोणतेही बिल सापडले नाही',
      'invoice_unavailable': 'बिल उपलब्ध नाही',
      'something_went_wrong': 'काहीतरी चूक झाली',
      'retry': 'पुन्हा प्रयत्न करा',
      'view_invoice': 'बिल पहा',
      'non_gst_commercial_invoice': 'व्यावसायिक बिल (नॉन-जीएसटी)',
      'pdf_available': 'पीडीएफ उपलब्ध',
      'pdf_on_demand': 'ऑन-डिमांड पीडीएफ',
    },
  };

  String translate(String key) {
    final langCode = locale.languageCode;
    return _localizedValues[langCode]?[key] ??
        _localizedValues['en']?[key] ??
        key;
  }

  /// Centralized phrase lookup for UI strings.
  /// Returns [english] as-is when locale is 'en', or the localized Hindi/Marathi translation.
  String tr(String english) {
    final langCode = locale.languageCode;
    if (langCode == 'en' || english.isEmpty) return english;
    final exact = kLocalizedPhrases[langCode]?[english];
    if (exact != null) return exact;

    // Handle common dynamic phrases emitted by controllers/repositories
    final ordersMatch = RegExp(r'^(\d+) orders$').firstMatch(english);
    if (ordersMatch != null) {
      return trParams('{count} orders', {'count': ordersMatch.group(1)!});
    }
    final basketPctMatch = RegExp(r'^(\d+)% of Basket$').firstMatch(english);
    if (basketPctMatch != null) {
      return trParams('{pct}% of Basket', {'pct': basketPctMatch.group(1)!});
    }
    final dayAtMatch = RegExp(r'^(Today|Tomorrow) at (.+)$').firstMatch(english);
    if (dayAtMatch != null) {
      return trParams('{day} at {time}', {
        'day': tr(dayAtMatch.group(1)!),
        'time': dayAtMatch.group(2)!,
      });
    }
    final monthYearMatch = RegExp(
      r'^(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec) (\d{4})$',
    ).firstMatch(english);
    if (monthYearMatch != null) {
      return trParams('{month} {year}', {
        'month': tr(monthYearMatch.group(1)!),
        'year': monthYearMatch.group(2)!,
      });
    }
    final driverMatch = RegExp(r'^Driver: (.+) • (.+)$').firstMatch(english);
    if (driverMatch != null) {
      return trParams('Driver: {name} • {phone}', {
        'name': driverMatch.group(1)!,
        'phone': driverMatch.group(2)!,
      });
    }
    final updatedByMatch = RegExp(r'^Updated by (.+)$').firstMatch(english);
    if (updatedByMatch != null) {
      return trParams('Updated by {actor}', {'actor': updatedByMatch.group(1)!});
    }

    return english;
  }

  /// Replaces `{key}` placeholders in a localized phrase.
  String trParams(String englishTemplate, Map<String, String> params) {
    var result = tr(englishTemplate);
    params.forEach((key, value) {
      result = result.replaceAll('{$key}', value);
    });
    return result;
  }

  String statusLabel(String rawStatus) {
    final normalized = rawStatus.toUpperCase().trim().replaceAll(' ', '_');
    switch (normalized) {
      case 'PLACED':
        return translate('status_placed');
      case 'CONFIRMED':
        return translate('status_confirmed');
      case 'PROCESSING':
        return translate('status_processing');
      case 'OUT_FOR_DELIVERY':
        return translate('status_out_for_delivery');
      case 'DELIVERED':
        return translate('status_delivered');
      case 'CANCELLED':
        return translate('status_cancelled');
      case 'PENDING':
        return translate('status_pending');
      case 'PAID':
        return translate('status_paid');
      case 'FAILED':
        return tr('Failed');
      case 'DELIVERY_FAILED':
        return tr('Delivery Failed');
      case 'OPEN':
        return tr('Open');
      case 'APPROVED':
        return tr('Approved');
      case 'ACTIVE':
        return translate('active_status');
      case 'BLOCKED':
        return tr('Blocked');
      case 'REJECTED':
        return tr('Rejected');
      case 'CLOSED':
        return tr('Closed');
      case 'WAITING_APPROVAL':
        return tr('Waiting Approval');
      case 'READY_FOR_DELIVERY':
        return tr('Ready For Delivery');
      case 'PICKED_UP':
        return tr('Picked Up');
      case 'ASSIGNED':
        return tr('Assigned');
      case 'NOT_ASSIGNED':
        return tr('Not Assigned');
      case 'RETURNED':
        return tr('Returned');
      default:
        return rawStatus
            .replaceAll('_', ' ')
            .split(' ')
            .map(
              (w) => w.isEmpty
                  ? ''
                  : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}',
            )
            .join(' ');
    }
  }

  String paymentMethodLabel(String rawMethod) {
    final upper = rawMethod.toUpperCase();
    if (upper.contains('COD') || upper.contains('CASH')) {
      return tr('Cash on Delivery (COD)');
    }
    if (upper.contains('ONLINE') || upper.contains('RAZORPAY') || upper.contains('UPI')) {
      return tr('Online Payment');
    }
    return tr(rawMethod);
  }

  String categoryLabel(String rawCategory) {
    final lower = rawCategory.toLowerCase();
    if (lower.contains('cow')) return cowMilk;
    if (lower.contains('buffalo')) return buffaloMilk;
    if (lower.contains('curd') || lower.contains('taak') || lower.contains('dahi') || lower.contains('chaas')) {
      return curdTaak;
    }
    if (lower.contains('paneer') || lower.contains('butter') || lower.contains('makhan')) {
      return paneerButter;
    }
    if (lower.contains('ghee')) return artisanalGhee;
    return tr(rawCategory);
  }

  String crateBreakdown(int crateCount, int looseCount) {
    if (crateCount > 0 && looseCount > 0) {
      return '$crateCount ${crateCount == 1 ? crate : crates} + $looseCount $loosePkts';
    } else if (crateCount > 0) {
      return '$crateCount ${crateCount == 1 ? crate : crates}';
    } else {
      return '$looseCount $loosePkts';
    }
  }

  String crateRuleLabel(int unitsPerCrate, double cratePrice) {
    return trParams(
      '1 Crate = {units} pkts (₹{price})',
      {'units': '$unitsPerCrate', 'price': cratePrice.toStringAsFixed(2)},
    );
  }

  String greeting(String ownerName) {
    return trParams('Namaste, {name} 🙏', {'name': ownerName});
  }

  // Getters for frequently used strings
  String get appTitle => translate('app_title');
  String get tagline => translate('tagline');
  String get home => translate('home');
  String get catalog => translate('catalog');
  String get orders => translate('orders');
  String get invoices => translate('invoices');
  String get profile => translate('profile');
  String get orderingOpen => translate('ordering_open');
  String get orderingClosed => translate('ordering_closed');
  String get windowClosedMessage => translate('window_closed_message');
  String get nextOpeningAt => translate('next_opening_at');
  String get debtBlockTitle => translate('debt_block_title');
  String get debtBlockDesc => translate('debt_block_desc');
  String get viewOrder => translate('view_order');
  String get orderUsual => translate('order_usual');
  String get quickAdd => translate('quick_add');
  String get addToCart => translate('add_to_cart');
  String get crate => translate('crate');
  String get crates => translate('crates');
  String get loosePkts => translate('loose_pkts');
  String get total => translate('total');
  String get placeOrder => translate('place_order');
  String get cowMilk => translate('cow_milk');
  String get buffaloMilk => translate('buffalo_milk');
  String get curdTaak => translate('curd_taak');
  String get paneerButter => translate('paneer_butter');
  String get artisanalGhee => translate('artisanal_ghee');
  String get cart => translate('cart');
  String get yourBasket => translate('your_basket');
  String get itemsReserved => translate('items_reserved');
  String get itemsSubtotal => translate('items_subtotal');
  String get dawnDelivery => translate('dawn_delivery');
  String get account => translate('account');
  String get accountSettings => translate('account_settings');
  String get myPurchases => translate('my_purchases');
  String get purchasesAnalytics => translate('purchases_analytics');
  String get monthlyPurchases => translate('monthly_purchases');
  String get topStaples => translate('top_staples');
  String get settlementRatio => translate('settlement_ratio');
  String get weeklySpendRhythm => translate('weekly_spend_rhythm');
  String get ordersFinance => translate('orders_finance');
  String get paymentsLedger => translate('payments_ledger');
  String get deliveryAddresses => translate('delivery_addresses');
  String get businessInfo => translate('business_info');
  String get preferencesSettings => translate('preferences_settings');
  String get languageSelect => translate('language_select');
  String get dawnAlerts => translate('dawn_alerts');
  String get orderWindowAlert => translate('order_window_alert');
  String get careGovernance => translate('care_governance');
  String get helpSupport => translate('help_support');
  String get aboutYogMilk => translate('about_yog_milk');
  String get legalPolicies => translate('legal_policies');
  String get signOut => translate('sign_out');
  String get activeStatus => translate('active_status');
  String get customerId => translate('customer_id');
  String get morningDrop => translate('morning_drop');
  String get addNewAddress => translate('add_new_address');
  String get editAddress => translate('edit_address');
  String get setAsDefault => translate('set_as_default');
  String get addressTitle => translate('address_title');
  String get streetAddress => translate('street_address');
  String get areaLandmark => translate('area_landmark');
  String get pincode => translate('pincode');
  String get contactPerson => translate('contact_person');
  String get contactPhone => translate('contact_phone');
  String get saveAddress => translate('save_address');
  String get fssaiLicNumber => translate('fssai_lic_number');
  String get taxExemptionTitle => translate('tax_exemption_title');
  String get taxExemptionDesc => translate('tax_exemption_desc');
  String get free => translate('free');
  String get packagingColdChain => translate('packaging_coldchain');
  String get totalToPay => translate('total_to_pay');
  String get checkout => translate('checkout');
  String get emptyCartTitle => translate('empty_cart_title');
  String get emptyCartDesc => translate('empty_cart_desc');
  String get browseCatalog => translate('browse_catalog');
  String get reorderReviewTitle => translate('reorder_review_title');
  String get addItemsToCart => translate('add_items_to_cart');
  String get clearCart => translate('clear_cart');
  String get searchPlaceholder => translate('search_placeholder');
  String get outOfStock => translate('out_of_stock');
  String get purityGuarantee => translate('purity_guarantee');
  String get nonGstNotice => translate('non_gst_notice');
  String get addMoreItems => translate('add_more_items');
  String get deliveryDestination => translate('delivery_destination');
  String get accountOnHoldBadge => translate('account_on_hold_badge');
  String get accountPausedHeadline => translate('account_paused_headline');
  String get accountPausedDesc => translate('account_paused_desc');
  String get statusDetails => translate('status_details');
  String get contactWhatsapp => translate('contact_whatsapp');
  String get callOperations => translate('call_operations');
  String get viewPastInvoices => translate('view_past_invoices');
  String get midCheckoutClosedTitle => translate('mid_checkout_closed_title');
  String get savedCartMsg => translate('saved_cart_msg');
  String get nextOrderingWindow => translate('next_ordering_window');
  String get notifyWhenOpens => translate('notify_when_opens');
  String get viewSavedCart => translate('view_saved_cart');
  String get backToHome => translate('back_to_home');
  String get loginWelcomeHeading => translate('login_welcome_heading');
  String get loginWelcomeSubtitle => translate('login_welcome_subtitle');
  String get mobileNumberLabel => translate('mobile_number_label');
  String get enterMobileHint => translate('enter_mobile_hint');
  String get continueBtn => translate('continue_btn');
  String get smsOtpNotice => translate('sms_otp_notice');
  String get invalidMobileError => translate('invalid_mobile_error');
  String get termsPrivacyNotice => translate('terms_privacy_notice');
  String get verifyNumberHeading => translate('verify_number_heading');
  String get otpSentPrefix => translate('otp_sent_prefix');
  String get verifyOtpBtn => translate('verify_otp_btn');
  String get resendOtpBtn => translate('resend_otp_btn');
  String get resendInPrefix => translate('resend_in_prefix');
  String get changeMobileNumber => translate('change_mobile_number');
  String get invalidOtpError => translate('invalid_otp_error');
  String get expiredOtpError => translate('expired_otp_error');
  String get checkingRetailerProfile => translate('checking_retailer_profile');
  String get regStepOwner => translate('reg_step_owner');
  String get regStepBusiness => translate('reg_step_business');
  String get regStepAddress => translate('reg_step_address');
  String get regStepReview => translate('reg_step_review');
  String get regSameAsShop => translate('reg_same_as_shop');
  String get regNextBtn => translate('reg_next_btn');
  String get regBackBtn => translate('reg_back_btn');
  String get regSubmitBtn => translate('reg_submit_btn');
  String get statusRejectedBadge => translate('status_rejected_badge');
  String get statusRejectedTitle => translate('status_rejected_title');
  String get statusRejectedDesc => translate('status_rejected_desc');
  String get statusSuspendedBadge => translate('status_suspended_badge');
  String get statusSuspendedTitle => translate('status_suspended_title');
  String get statusSuspendedDesc => translate('status_suspended_desc');
  String get statusDeactivatedBadge => translate('status_deactivated_badge');
  String get statusDeactivatedTitle => translate('status_deactivated_title');
  String get statusDeactivatedDesc => translate('status_deactivated_desc');
  String get signOutUseAnother => translate('sign_out_use_another');
  String get invoiceNumberLabel => translate('invoice_number');
  String get invoiceDateLabel => translate('invoice_date');
  String get orderNumberLabel => translate('order_number');
  String get invoiceTotalLabel => translate('invoice_total');
  String get amountPaidLabel => translate('amount_paid');
  String get outstandingBalanceLabel => translate('outstanding_balance');
  String get productLabel => translate('product');
  String get quantityLabel => translate('quantity');
  String get unitPriceLabel => translate('unit_price');
  String get subtotalLabel => translate('subtotal');
  String get deliveryChargesLabel => translate('delivery_charges');
  String get paymentStatusLabel => translate('payment_status');
  String get downloadPdfLabel => translate('download_pdf');
  String get previewInvoiceLabel => translate('preview_invoice');
  String get shareInvoiceLabel => translate('share_invoice');
  String get noInvoicesFoundLabel => translate('no_invoices_found');
  String get invoiceUnavailableLabel => translate('invoice_unavailable');
  String get somethingWentWrongLabel => translate('something_went_wrong');
  String get retryLabel => translate('retry');
  String get viewInvoiceLabel => translate('view_invoice');
  String get nonGstCommercialInvoiceLabel =>
      translate('non_gst_commercial_invoice');
  String get pdfAvailableLabel => translate('pdf_available');
  String get pdfOnDemandLabel => translate('pdf_on_demand');
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      ['en', 'hi', 'mr'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(AppLocalizations(locale));
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
