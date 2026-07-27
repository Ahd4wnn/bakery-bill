// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Bakery Billing System';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get login => 'Log in';

  @override
  String get bakeryOwners => 'Bakery Owners';

  @override
  String get overview => 'Overview';

  @override
  String get owners => 'Owners';

  @override
  String get customers => 'Customers';

  @override
  String get logs => 'Logs';

  @override
  String get newSale => 'New Sale';

  @override
  String get sales => 'Sales';

  @override
  String get products => 'Products';

  @override
  String get categories => 'Categories';

  @override
  String get expenses => 'Expenses';

  @override
  String get billing => 'Billing';

  @override
  String get billHistory => 'Bill History';

  @override
  String get history => 'History';

  @override
  String get settings => 'Settings';

  @override
  String get staffManagement => 'Staff Management';

  @override
  String get staffManagementDesc =>
      'Add, deactivate, or remove salespeople and production staff';

  @override
  String get connectedDevices => 'Connected Devices';

  @override
  String get connectedDevicesDesc => 'Pair a barcode scanner or label printer';

  @override
  String get helpSupport => 'Help & Support';

  @override
  String get helpSupportDesc => 'Ask how to do something in the app';

  @override
  String get language => 'Language';

  @override
  String get logout => 'Log out';

  @override
  String get addOwner => 'Add Owner';

  @override
  String get addProduct => 'Add Product';

  @override
  String get addCategory => 'Add Category';

  @override
  String get searchProducts => 'Search products…';

  @override
  String get quickAdd => 'Quick add';

  @override
  String get checkout => 'Checkout';

  @override
  String get completeSale => 'Complete Sale';

  @override
  String get total => 'Total';

  @override
  String get paymentMethod => 'Payment method';

  @override
  String get cash => 'Cash';

  @override
  String get card => 'Card';

  @override
  String get upi => 'UPI';

  @override
  String get other => 'Other';

  @override
  String get upiCash => 'UPI & Cash';

  @override
  String get due => 'Due';

  @override
  String get discount => 'Discount';

  @override
  String get tax => 'Tax';

  @override
  String get amountPaid => 'Amount paid';

  @override
  String get customerName => 'Name';

  @override
  String get phoneNumber => 'Phone number';

  @override
  String get noCustomersMatch => 'No customers match this filter.';

  @override
  String get exportCsv => 'Export as CSV';

  @override
  String get allBakeries => 'All bakeries';

  @override
  String get noDevicePaired => 'No device paired';

  @override
  String get pairDevice => 'Pair device';

  @override
  String get retry => 'Retry';

  @override
  String get cancel => 'Cancel';

  @override
  String get production => 'Production';

  @override
  String get items => 'Items';

  @override
  String get staff => 'Staff';

  @override
  String get salesperson => 'Salesperson';

  @override
  String get productionStaff => 'Production Staff';

  @override
  String get addSalesperson => 'Add Salesperson';

  @override
  String get addProductionStaff => 'Add Production Staff';

  @override
  String get bakeryDetails => 'Bakery Details';

  @override
  String get bakeryDetailsDesc =>
      'Name, contact info, and UPI ID for QR payments';

  @override
  String get upiId => 'UPI ID';

  @override
  String get showPaymentQr => 'Show payment QR';

  @override
  String get scanToPay => 'Scan to pay';

  @override
  String get quickAddProduct => 'Quick Add Product';

  @override
  String get bulkUpload => 'Bulk upload';

  @override
  String get bulkUploadProducts => 'Bulk Upload Products';

  @override
  String get notifications => 'Notifications';

  @override
  String get add => 'Add';

  @override
  String get save => 'Save';

  @override
  String get address => 'Address';

  @override
  String get phone => 'Phone';

  @override
  String get bakeryName => 'Bakery name';

  @override
  String get addUpiIdFirst =>
      'Add a UPI ID in Settings → Bakery Details first.';

  @override
  String get enterUpiAmountFirst => 'Enter a UPI amount first.';

  @override
  String get whatTheyBought => 'What they bought';

  @override
  String get close => 'Close';

  @override
  String noStaffYet(String role) {
    return 'No $role yet. Tap + to add one.';
  }

  @override
  String deleteStaffConfirmTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get actionCannotBeUndone => 'This cannot be undone.';

  @override
  String get delete => 'Delete';

  @override
  String get deactivate => 'Deactivate';

  @override
  String get activate => 'Activate';

  @override
  String get resetPassword => 'Reset password';

  @override
  String get invoice => 'Invoice';

  @override
  String get subtotal => 'Subtotal';

  @override
  String get customer => 'Customer';

  @override
  String get servedBy => 'Served by';

  @override
  String get payment => 'Payment';

  @override
  String get thankYou => 'Thank you!';
}
