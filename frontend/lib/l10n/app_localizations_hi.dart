// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'बेकरी बिलिंग सिस्टम';

  @override
  String get email => 'ईमेल';

  @override
  String get password => 'पासवर्ड';

  @override
  String get login => 'लॉग इन करें';

  @override
  String get bakeryOwners => 'बेकरी मालिक';

  @override
  String get overview => 'अवलोकन';

  @override
  String get owners => 'मालिक';

  @override
  String get customers => 'ग्राहक';

  @override
  String get logs => 'लॉग';

  @override
  String get newSale => 'नई बिक्री';

  @override
  String get sales => 'बिक्री';

  @override
  String get products => 'उत्पाद';

  @override
  String get categories => 'श्रेणियाँ';

  @override
  String get expenses => 'खर्च';

  @override
  String get billing => 'बिलिंग';

  @override
  String get billHistory => 'बिल इतिहास';

  @override
  String get history => 'इतिहास';

  @override
  String get settings => 'सेटिंग्स';

  @override
  String get staffManagement => 'स्टाफ प्रबंधन';

  @override
  String get staffManagementDesc =>
      'सेल्सपर्सन और प्रोडक्शन स्टाफ जोड़ें, निष्क्रिय करें या हटाएँ';

  @override
  String get connectedDevices => 'जुड़े हुए उपकरण';

  @override
  String get connectedDevicesDesc => 'बारकोड स्कैनर या लेबल प्रिंटर जोड़ें';

  @override
  String get helpSupport => 'सहायता';

  @override
  String get helpSupportDesc => 'ऐप में कुछ कैसे करें, पूछें';

  @override
  String get language => 'भाषा';

  @override
  String get logout => 'लॉग आउट';

  @override
  String get addOwner => 'मालिक जोड़ें';

  @override
  String get addProduct => 'उत्पाद जोड़ें';

  @override
  String get addCategory => 'श्रेणी जोड़ें';

  @override
  String get searchProducts => 'उत्पाद खोजें…';

  @override
  String get quickAdd => 'त्वरित जोड़ें';

  @override
  String get checkout => 'चेकआउट';

  @override
  String get completeSale => 'बिक्री पूर्ण करें';

  @override
  String get total => 'कुल';

  @override
  String get paymentMethod => 'भुगतान का तरीका';

  @override
  String get cash => 'नकद';

  @override
  String get card => 'कार्ड';

  @override
  String get upi => 'यूपीआई';

  @override
  String get other => 'अन्य';

  @override
  String get upiCash => 'यूपीआई और नकद';

  @override
  String get due => 'बकाया';

  @override
  String get discount => 'छूट';

  @override
  String get tax => 'कर';

  @override
  String get amountPaid => 'भुगतान की गई राशि';

  @override
  String get customerName => 'नाम';

  @override
  String get phoneNumber => 'फ़ोन नंबर';

  @override
  String get noCustomersMatch => 'इस फ़िल्टर से कोई ग्राहक मेल नहीं खाता।';

  @override
  String get exportCsv => 'CSV के रूप में निर्यात करें';

  @override
  String get allBakeries => 'सभी बेकरी';

  @override
  String get noDevicePaired => 'कोई उपकरण जुड़ा नहीं है';

  @override
  String get pairDevice => 'उपकरण जोड़ें';

  @override
  String get retry => 'पुनः प्रयास करें';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get production => 'उत्पादन';

  @override
  String get items => 'आइटम';

  @override
  String get staff => 'स्टाफ';

  @override
  String get salesperson => 'सेल्सपर्सन';

  @override
  String get productionStaff => 'उत्पादन स्टाफ';

  @override
  String get addSalesperson => 'सेल्सपर्सन जोड़ें';

  @override
  String get addProductionStaff => 'उत्पादन स्टाफ जोड़ें';

  @override
  String get bakeryDetails => 'बेकरी विवरण';

  @override
  String get bakeryDetailsDesc =>
      'नाम, संपर्क जानकारी, और QR भुगतान के लिए UPI ID';

  @override
  String get upiId => 'UPI ID';

  @override
  String get showPaymentQr => 'भुगतान QR दिखाएँ';

  @override
  String get scanToPay => 'भुगतान के लिए स्कैन करें';

  @override
  String get quickAddProduct => 'उत्पाद त्वरित जोड़ें';

  @override
  String get bulkUpload => 'बल्क अपलोड';

  @override
  String get bulkUploadProducts => 'उत्पाद बल्क अपलोड करें';

  @override
  String get notifications => 'सूचनाएँ';

  @override
  String get add => 'जोड़ें';

  @override
  String get save => 'सहेजें';

  @override
  String get address => 'पता';

  @override
  String get phone => 'फ़ोन';

  @override
  String get bakeryName => 'बेकरी का नाम';

  @override
  String get addUpiIdFirst => 'पहले सेटिंग्स → बेकरी विवरण में UPI ID जोड़ें।';

  @override
  String get enterUpiAmountFirst => 'पहले UPI राशि दर्ज करें।';

  @override
  String get whatTheyBought => 'उन्होंने क्या खरीदा';

  @override
  String get close => 'बंद करें';

  @override
  String noStaffYet(String role) {
    return 'अभी तक कोई $role नहीं है। जोड़ने के लिए + दबाएँ।';
  }

  @override
  String deleteStaffConfirmTitle(String name) {
    return '$name को हटाएँ?';
  }

  @override
  String get actionCannotBeUndone => 'इसे पूर्ववत नहीं किया जा सकता।';

  @override
  String get delete => 'हटाएँ';

  @override
  String get deactivate => 'निष्क्रिय करें';

  @override
  String get activate => 'सक्रिय करें';

  @override
  String get resetPassword => 'पासवर्ड रीसेट करें';

  @override
  String get invoice => 'चालान';

  @override
  String get subtotal => 'उप-योग';

  @override
  String get customer => 'ग्राहक';

  @override
  String get servedBy => 'विक्रेता';

  @override
  String get payment => 'भुगतान';

  @override
  String get thankYou => 'धन्यवाद!';
}
