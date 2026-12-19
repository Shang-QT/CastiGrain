import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../models/business_info.dart';
import '../models/supplier.dart';
import '../services/account_security_service.dart';
import '../services/business_info_repository.dart';
import '../services/firestore_business_info_repository.dart';
import '../services/firestore_supplier_repository.dart';
import '../services/firestore_user_repository.dart';
import '../services/supplier_repository.dart';
import '../services/user_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_list_controls.dart';
import '../widgets/inventory_widgets.dart';
import '../widgets/purchase_widgets.dart';

/// Admin Settings: administrator profile, business information, supplier
/// management, and account security.
///
/// Purchases deliberately has no Add Supplier action; suppliers are created
/// and maintained here and only selected from the purchase workflow.
class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({
    super.key,
    this.supplierRepository,
    this.userRepository,
    this.businessInfoRepository,
    this.accountSecurityService,
    this.user,
    this.adminUid,
  });

  final SupplierRepository? supplierRepository;
  final UserRepository? userRepository;
  final BusinessInfoRepository? businessInfoRepository;
  final AccountSecurityService? accountSecurityService;

  /// Signed-in administrator profile passed from the admin shell. When
  /// omitted, the current Firebase Authentication account is used.
  final AppUser? user;

  /// Optional account id used to load the profile when [user] is unavailable.
  final String? adminUid;

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

enum _SettingsView { menu, profile, business, suppliers, security }

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  late final SupplierRepository _supplierRepository =
      widget.supplierRepository ?? FirestoreSupplierRepository();
  late final UserRepository _userRepository =
      widget.userRepository ?? FirestoreUserRepository();
  late final BusinessInfoRepository _businessInfoRepository =
      widget.businessInfoRepository ?? FirestoreBusinessInfoRepository();
  late final AccountSecurityService _securityService =
      widget.accountSecurityService ?? FirebaseAccountSecurityService();

  late Stream<List<Supplier>> _suppliersStream = _supplierRepository
      .watchSuppliers(includeArchived: true);

  final _profileFormKey = GlobalKey<FormState>();
  final _businessFormKey = GlobalKey<FormState>();
  final _contactController = TextEditingController();
  final _businessNameController = TextEditingController();
  final _businessAddressController = TextEditingController();
  final _businessContactController = TextEditingController();
  final _supplierSearchController = TextEditingController();

  late AppUser? _adminUser = widget.user;
  late bool _profileLoading = widget.user == null;
  String? _profileError;
  bool _savingProfile = false;

  late bool _businessLoading = true;
  String? _businessError;
  bool _savingBusiness = false;

  String _supplierQuery = '';
  bool _supplierBusy = false;
  bool _loggingOut = false;
  _SettingsView _view = _SettingsView.menu;

  @override
  void initState() {
    super.initState();
    if (_adminUser != null) {
      _contactController.text = _adminUser!.contactNumber ?? '';
    } else {
      _loadAdminProfile();
    }
    _loadBusinessInfo();
  }

  @override
  void didUpdateWidget(covariant AdminSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.user != null && !identical(widget.user, oldWidget.user)) {
      _adminUser = widget.user;
      _profileError = null;
      _profileLoading = false;
      _contactController.text = _adminUser?.contactNumber ?? '';
    }
  }

  @override
  void dispose() {
    _contactController.dispose();
    _businessNameController.dispose();
    _businessAddressController.dispose();
    _businessContactController.dispose();
    _supplierSearchController.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _loadAdminProfile() async {
    if (!_profileLoading) {
      setState(() {
        _profileLoading = true;
        _profileError = null;
      });
    } else {
      _profileError = null;
    }
    try {
      String? uid = widget.user?.uid ?? widget.adminUid;
      if (uid == null) {
        try {
          uid = FirebaseAuth.instance.currentUser?.uid;
        } catch (_) {
          uid = null;
        }
      }
      if (uid == null || uid.isEmpty) {
        if (!mounted) return;
        setState(() {
          _profileLoading = false;
          _profileError = 'No signed-in administrator account was found.';
        });
        return;
      }
      final profile = await _userRepository.fetchProfile(uid);
      if (!mounted) return;
      if (profile == null) {
        setState(() {
          _profileLoading = false;
          _profileError =
              'Profile information is unavailable for this account.';
        });
        return;
      }
      setState(() {
        _adminUser = profile;
        _profileLoading = false;
        _profileError = null;
        _contactController.text = profile.contactNumber ?? '';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _profileLoading = false;
        _profileError =
            'Unable to load your profile. Check your connection and try again.';
      });
    }
  }

  Future<void> _loadBusinessInfo() async {
    try {
      final info = await _businessInfoRepository.fetchBusinessInfo();
      if (!mounted) return;
      setState(() {
        _businessLoading = false;
        _businessError = null;
        _businessNameController.text = info?.name ?? '';
        _businessAddressController.text = info?.address ?? '';
        _businessContactController.text = info?.contactNumber ?? '';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _businessLoading = false;
        _businessError =
            'Unable to load business information. Check your connection and '
            'try again.';
      });
    }
  }

  void _retryBusinessInfo() {
    if (_businessLoading) return;
    setState(() {
      _businessLoading = true;
      _businessError = null;
    });
    _loadBusinessInfo();
  }

  String? _validateContactNumber(String? value) {
    if ((value?.trim() ?? '').length > 40) {
      return 'Contact number must be 40 characters or fewer.';
    }
    return null;
  }

  Future<void> _saveProfile() async {
    if (_savingProfile) return;
    final user = _adminUser;
    if (user == null) return;
    FocusScope.of(context).unfocus();
    if (!(_profileFormKey.currentState?.validate() ?? false)) return;

    setState(() => _savingProfile = true);
    try {
      final updated = await _userRepository.updateProfile(
        uid: user.uid,
        fullName: user.fullName,
        contactNumber: _contactController.text,
      );
      if (!mounted) return;
      setState(() {
        _adminUser = updated;
        _contactController.text = updated.contactNumber ?? '';
      });
      _message('Profile updated.');
    } on UserProfileException catch (error) {
      _message(error.message);
    } catch (_) {
      _message('Your profile could not be updated. Please try again.');
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _saveBusinessInfo() async {
    if (_savingBusiness) return;
    FocusScope.of(context).unfocus();
    if (!(_businessFormKey.currentState?.validate() ?? false)) return;

    setState(() => _savingBusiness = true);
    final info = BusinessInfo(
      name: _businessNameController.text.trim(),
      address: _businessAddressController.text.trim(),
      contactNumber: _businessContactController.text.trim(),
    );
    try {
      await _businessInfoRepository.saveBusinessInfo(info);
      if (!mounted) return;
      setState(() {
        _businessNameController.text = info.name;
        _businessAddressController.text = info.address;
        _businessContactController.text = info.contactNumber;
      });
      _message('Business information saved.');
    } on BusinessInfoException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Business information could not be saved.');
    } catch (_) {
      _message('Business information could not be saved. Please try again.');
    } finally {
      if (mounted) setState(() => _savingBusiness = false);
    }
  }

  String? _validateRequired(
    String? value, {
    required String label,
    required int maxLength,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label is required.';
    if (text.length > maxLength) return '$label is too long.';
    return null;
  }

  Future<void> _addSupplier() async {
    if (_supplierBusy) return;
    final draft = await showDialog<SupplierDraft>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (_) => const _SupplierEditorDialog(),
    );
    if (draft == null || !mounted) return;
    setState(() => _supplierBusy = true);
    try {
      await _supplierRepository.addSupplier(draft);
      if (mounted) _message('Supplier added.');
    } on SupplierException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Supplier could not be added.');
    } catch (_) {
      _message('Supplier could not be added. Please try again.');
    } finally {
      if (mounted) setState(() => _supplierBusy = false);
    }
  }

  Future<void> _editSupplier(Supplier supplier) async {
    if (_supplierBusy) return;
    final draft = await showDialog<SupplierDraft>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (_) => _SupplierEditorDialog(supplier: supplier),
    );
    if (draft == null || !mounted) return;
    setState(() => _supplierBusy = true);
    try {
      await _supplierRepository.updateSupplier(
        supplierId: supplier.id,
        draft: draft,
      );
      if (mounted) _message('Supplier updated.');
    } on SupplierException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Supplier could not be updated.');
    } catch (_) {
      _message('Supplier could not be updated. Please try again.');
    } finally {
      if (mounted) setState(() => _supplierBusy = false);
    }
  }

  Future<void> _toggleArchived(Supplier supplier) async {
    if (_supplierBusy) return;
    if (!supplier.isArchived) {
      final confirmed = await _showConfirmDialog(
        title: 'Archive supplier?',
        message:
            '${supplier.name} will be hidden from new purchases. Existing '
            'purchase records keep their supplier information.',
        confirmLabel: 'Archive',
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => _supplierBusy = true);
    try {
      await _supplierRepository.setArchived(
        supplierId: supplier.id,
        archived: !supplier.isArchived,
      );
      if (mounted) {
        _message(
          supplier.isArchived
              ? 'Supplier restored and available for purchases.'
              : 'Supplier archived and hidden from new purchases.',
        );
      }
    } on SupplierException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Supplier could not be updated.');
    } catch (_) {
      _message('Supplier could not be updated. Please try again.');
    } finally {
      if (mounted) setState(() => _supplierBusy = false);
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (_) => _ChangePasswordDialog(securityService: _securityService),
    );
    if (changed == true && mounted) {
      _message('Password updated.');
    }
  }

  Future<bool?> _showConfirmDialog({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = true,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.screenTitle,
            fontWeight: AppFontWeights.bold,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(
            color: AppColors.inkSoft,
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.medium,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: ValueKey(
              destructive ? 'confirm-destructive-action' : 'confirm-action',
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: destructive
                  ? AppColors.danger
                  : AppColors.accent,
              foregroundColor: destructive ? AppColors.surface : AppColors.ink,
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout() async {
    if (_loggingOut) return;
    final confirmed = await _showConfirmDialog(
      title: 'Log out?',
      message:
          'You will be signed out of the administrator account and returned '
          'to the login screen.',
      confirmLabel: 'Log out',
    );
    if (confirmed != true || !mounted) return;

    setState(() => _loggingOut = true);
    try {
      await _securityService.signOut();
    } catch (_) {
      // Navigation still returns the user to Login even if sign-out failed,
      // matching the existing customer logout behavior.
    }
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }

  void _clearSupplierSearch() {
    _supplierSearchController.clear();
    setState(() => _supplierQuery = '');
  }

  void _openView(_SettingsView view) {
    FocusScope.of(context).unfocus();
    setState(() => _view = view);
  }

  void _showMenu() {
    FocusScope.of(context).unfocus();
    setState(() => _view = _SettingsView.menu);
  }

  @override
  Widget build(BuildContext context) {
    final Widget page;
    switch (_view) {
      case _SettingsView.menu:
        page = _buildMenu();
      case _SettingsView.profile:
        page = _buildProfileView();
      case _SettingsView.business:
        page = _buildBusinessView();
      case _SettingsView.suppliers:
        page = _buildSupplierView();
      case _SettingsView.security:
        page = _buildSecurityView();
    }

    return PopScope(
      canPop: _view == _SettingsView.menu,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _view != _SettingsView.menu) _showMenu();
      },
      child: InventoryPageScaffold(key: ValueKey(_view), children: [page]),
    );
  }

  Widget _buildMenu() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InventoryPageHeader(
          eyebrow: 'ADMIN',
          title: 'Settings',
          onBack: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 18),
        _SettingsSurface(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SettingsProfileHeader(
                user: _adminUser,
                loading: _profileLoading,
                error: _profileError,
              ),
              const Divider(height: 1, color: AppColors.border),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
                child: Column(
                  children: [
                    _SettingsMenuItem(
                      key: const ValueKey('settings-profile-menu'),
                      icon: Icons.person_outline_rounded,
                      label: 'Admin Profile',
                      onTap: () => _openView(_SettingsView.profile),
                    ),
                    _SettingsMenuItem(
                      key: const ValueKey('settings-business-menu'),
                      icon: Icons.storefront_outlined,
                      label: 'Business Information',
                      onTap: () => _openView(_SettingsView.business),
                    ),
                    _SettingsMenuItem(
                      key: const ValueKey('settings-suppliers-menu'),
                      icon: Icons.local_shipping_outlined,
                      label: 'Supplier Management',
                      onTap: () => _openView(_SettingsView.suppliers),
                    ),
                    _SettingsMenuItem(
                      key: const ValueKey('settings-security-menu'),
                      icon: Icons.lock_outline_rounded,
                      label: 'Account Security',
                      onTap: () => _openView(_SettingsView.security),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Divider(
                        height: 1,
                        indent: 4,
                        endIndent: 4,
                        color: AppColors.border,
                      ),
                    ),
                    _SettingsMenuItem(
                      key: const ValueKey('security-logout'),
                      icon: Icons.logout_rounded,
                      label: _loggingOut ? 'Logging out...' : 'Log Out',
                      danger: true,
                      onTap: _loggingOut ? null : _confirmLogout,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProfileView() {
    final user = _adminUser;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InventoryPageHeader(title: 'Admin Profile', onBack: _showMenu),
        const SizedBox(height: 14),
        const _SettingsIntro('Your administrator account details.'),
        const SizedBox(height: 10),
        _SettingsSurface(
          child: _profileLoading
              ? const _SettingsStatus(
                  loading: true,
                  message: 'Loading profile...',
                )
              : _profileError != null
              ? _SettingsStatus(
                  message: _profileError!,
                  onRetry: _loadAdminProfile,
                )
              : user == null
              ? _SettingsStatus(
                  message:
                      'Profile information is unavailable for this account.',
                  onRetry: _loadAdminProfile,
                )
              : Form(
                  key: _profileFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ReadOnlySettingField(
                        label: 'Full name',
                        value: user.fullName.trim().isEmpty
                            ? 'Not set'
                            : user.fullName,
                      ),
                      const SizedBox(height: 14),
                      _ReadOnlySettingField(
                        label: 'Email address',
                        value: user.email.trim().isEmpty
                            ? 'Not set'
                            : user.email,
                        note: 'Email cannot be changed here.',
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        key: const ValueKey('admin-profile-contact-field'),
                        controller: _contactController,
                        enabled: !_savingProfile,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        style: purchaseFieldTextStyle,
                        decoration: purchaseFieldDecoration(
                          label: 'Contact number',
                          hint: 'e.g. 0917 555 0100',
                        ),
                        validator: _validateContactNumber,
                        onFieldSubmitted: (_) => _saveProfile(),
                      ),
                      const SizedBox(height: 14),
                      InventoryPrimaryButton(
                        key: const ValueKey('admin-profile-save'),
                        label: 'Save Profile',
                        loadingLabel: 'Saving...',
                        isLoading: _savingProfile,
                        onPressed: _saveProfile,
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildBusinessView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InventoryPageHeader(title: 'Business Information', onBack: _showMenu),
        const SizedBox(height: 14),
        const _SettingsIntro('Details shown for the rice trading business.'),
        const SizedBox(height: 10),
        _SettingsSurface(
          child: _businessLoading
              ? const _SettingsStatus(
                  loading: true,
                  message: 'Loading business information...',
                )
              : _businessError != null
              ? _SettingsStatus(
                  message: _businessError!,
                  onRetry: _retryBusinessInfo,
                )
              : Form(
                  key: _businessFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        key: const ValueKey('business-name-field'),
                        controller: _businessNameController,
                        enabled: !_savingBusiness,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        style: purchaseFieldTextStyle,
                        decoration: purchaseFieldDecoration(
                          label: 'Business name',
                        ),
                        validator: (value) => _validateRequired(
                          value,
                          label: 'Business name',
                          maxLength: 160,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const ValueKey('business-address-field'),
                        controller: _businessAddressController,
                        enabled: !_savingBusiness,
                        textCapitalization: TextCapitalization.sentences,
                        keyboardType: TextInputType.streetAddress,
                        minLines: 2,
                        maxLines: 3,
                        style: purchaseFieldTextStyle,
                        decoration: purchaseFieldDecoration(
                          label: 'Business address',
                        ),
                        validator: (value) => _validateRequired(
                          value,
                          label: 'Business address',
                          maxLength: 300,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const ValueKey('business-contact-field'),
                        controller: _businessContactController,
                        enabled: !_savingBusiness,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        style: purchaseFieldTextStyle,
                        decoration: purchaseFieldDecoration(
                          label: 'Business contact number',
                        ),
                        validator: (value) => _validateRequired(
                          value,
                          label: 'Business contact number',
                          maxLength: 40,
                        ),
                        onFieldSubmitted: (_) => _saveBusinessInfo(),
                      ),
                      const SizedBox(height: 14),
                      InventoryPrimaryButton(
                        key: const ValueKey('business-save'),
                        label: 'Save Business Information',
                        loadingLabel: 'Saving...',
                        isLoading: _savingBusiness,
                        onPressed: _saveBusinessInfo,
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildSupplierView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InventoryPageHeader(title: 'Supplier Management', onBack: _showMenu),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: _SettingsIntro('Chosen when recording new purchases.'),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              key: const ValueKey('add-supplier-button'),
              onPressed: _supplierBusy ? null : _addSupplier,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Add Supplier'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSearchField(
              fieldKey: const ValueKey('suppliers-search-field'),
              controller: _supplierSearchController,
              hintText: 'Search suppliers by name or contact number',
              onChanged: (value) => setState(() => _supplierQuery = value),
            ),
            if (_supplierBusy) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.taupeDeep,
                backgroundColor: AppColors.surfaceMuted,
              ),
            ],
            const SizedBox(height: 12),
            StreamBuilder<List<Supplier>>(
              stream: _suppliersStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _SettingsSurface(
                    child: _SettingsStatus(
                      message:
                          'Check your connection and sign-in, then try again.',
                      onRetry: () => setState(() {
                        _suppliersStream = _supplierRepository.watchSuppliers(
                          includeArchived: true,
                        );
                      }),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const _SettingsSurface(
                    child: _SettingsStatus(
                      loading: true,
                      message: 'Loading suppliers...',
                    ),
                  );
                }

                final suppliers = snapshot.data!;
                if (suppliers.isEmpty) {
                  return const _SettingsSurface(
                    child: _SupplierEmptyState(
                      title: 'No suppliers yet',
                      message:
                          'Add a supplier here first. It will then appear in the '
                          'New Purchase supplier list.',
                    ),
                  );
                }

                final query = _supplierQuery.trim().toLowerCase();
                final visible = query.isEmpty
                    ? suppliers
                    : suppliers.where((supplier) {
                        final name = supplier.name.toLowerCase();
                        final phone = (supplier.phone ?? '').toLowerCase();
                        return name.contains(query) || phone.contains(query);
                      }).toList();

                if (visible.isEmpty) {
                  return _SettingsSurface(
                    child: _SupplierEmptyState(
                      title: 'No suppliers found',
                      message:
                          'No supplier matches "$query". Try searching by name '
                          'or contact number.',
                      actionLabel: 'Clear search',
                      onAction: _clearSupplierSearch,
                    ),
                  );
                }

                return _SettingsSurface(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var index = 0; index < visible.length; index++) ...[
                        _SupplierRow(
                          supplier: visible[index],
                          busy: _supplierBusy,
                          onEdit: () => _editSupplier(visible[index]),
                          onToggleArchived: () =>
                              _toggleArchived(visible[index]),
                        ),
                        if (index != visible.length - 1)
                          const Divider(
                            height: 1,
                            indent: 14,
                            endIndent: 14,
                            color: AppColors.border,
                          ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSecurityView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InventoryPageHeader(title: 'Account Security', onBack: _showMenu),
        const SizedBox(height: 14),
        const _SettingsIntro('Manage your password and current session.'),
        const SizedBox(height: 10),
        _SettingsSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InventorySecondaryButton(
                key: const ValueKey('security-change-password'),
                label: 'Change Password',
                onPressed: _loggingOut ? null : _showChangePasswordDialog,
              ),
              const SizedBox(height: 10),
              InventorySecondaryButton(
                key: const ValueKey('security-logout'),
                label: _loggingOut ? 'Logging out...' : 'Log Out',
                danger: true,
                onPressed: _loggingOut ? null : _confirmLogout,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsIntro extends StatelessWidget {
  const _SettingsIntro(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.inkSoft,
        fontSize: AppTextSizes.body,
        fontWeight: AppFontWeights.regular,
        height: 1.35,
      ),
    );
  }
}

class _SettingsProfileHeader extends StatelessWidget {
  const _SettingsProfileHeader({
    required this.user,
    required this.loading,
    required this.error,
  });

  final AppUser? user;
  final bool loading;
  final String? error;

  String get _displayName {
    final name = user?.fullName.trim() ?? '';
    return name.isEmpty ? 'Administrator' : name;
  }

  String get _subtitle {
    final account = user;
    if (account == null) {
      if (loading) return 'Loading profile...';
      if (error != null) return 'Profile unavailable';
      return 'Administrator';
    }
    final email = account.email.trim();
    return email.isEmpty ? 'Administrator' : email;
  }

  String get _initials {
    final parts = _displayName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'A';
    final first = parts.first.substring(0, 1);
    final second = parts.length > 1 ? parts[1].substring(0, 1) : '';
    return '$first$second'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.surfaceMuted,
              shape: BoxShape.circle,
            ),
            child: Text(
              _initials,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: AppTextSizes.cardTitle,
                fontWeight: AppFontWeights.bold,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.cardTitle,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.regular,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsMenuItem extends StatelessWidget {
  const _SettingsMenuItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final foreground = danger ? AppColors.danger : AppColors.ink;
    final iconColor = danger ? AppColors.danger : AppColors.inkSoft;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Row(
            children: [
              Icon(icon, size: 21, color: iconColor),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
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

class _SettingsSurface extends StatelessWidget {
  const _SettingsSurface({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _SettingsStatus extends StatelessWidget {
  const _SettingsStatus({
    required this.message,
    this.loading = false,
    this.onRetry,
  });

  final String message;
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          if (loading) ...[
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: AppColors.inkSoft,
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: AppTextSizes.body,
              fontWeight: AppFontWeights.medium,
              height: 1.4,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 6),
            TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ],
      ),
    );
  }
}

class _ReadOnlySettingField extends StatelessWidget {
  const _ReadOnlySettingField({
    required this.label,
    required this.value,
    this.note,
  });

  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.inkSoft,
            fontSize: AppTextSizes.caption,
            fontWeight: AppFontWeights.medium,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.medium,
          ),
        ),
        if (note != null) ...[
          const SizedBox(height: 2),
          Text(
            note!,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: AppTextSizes.caption,
              fontWeight: AppFontWeights.regular,
            ),
          ),
        ],
      ],
    );
  }
}

class _SupplierEmptyState extends StatelessWidget {
  const _SupplierEmptyState({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.sectionHeader,
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: AppTextSizes.body,
              fontWeight: AppFontWeights.medium,
              height: 1.4,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class _SupplierRow extends StatelessWidget {
  const _SupplierRow({
    required this.supplier,
    required this.busy,
    required this.onEdit,
    required this.onToggleArchived,
  });

  final Supplier supplier;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onToggleArchived;

  @override
  Widget build(BuildContext context) {
    final phone = supplier.phone?.trim();
    final details = [
      if (supplier.contactPerson != null) supplier.contactPerson!,
      if (supplier.address != null) supplier.address!,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 11, 6, 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          supplier.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: AppTextSizes.body,
                            fontWeight: AppFontWeights.semiBold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      PurchaseStatusChip(
                        label: supplier.isArchived ? 'Archived' : 'Active',
                        tone: supplier.isArchived
                            ? PurchaseChipTone.muted
                            : PurchaseChipTone.sage,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    phone == null || phone.isEmpty
                        ? 'No contact number'
                        : phone,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: AppTextSizes.caption,
                      fontWeight: AppFontWeights.medium,
                    ),
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      details.join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.caption,
                        fontWeight: AppFontWeights.regular,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          IconButton(
            key: ValueKey('supplier-edit-${supplier.id}'),
            onPressed: busy ? null : onEdit,
            tooltip: 'Edit supplier',
            icon: const Icon(Icons.edit_outlined),
            color: AppColors.ink,
            iconSize: 18,
          ),
          IconButton(
            key: ValueKey('supplier-archive-${supplier.id}'),
            onPressed: busy ? null : onToggleArchived,
            tooltip: supplier.isArchived
                ? 'Restore supplier'
                : 'Archive supplier',
            icon: Icon(
              supplier.isArchived
                  ? Icons.unarchive_outlined
                  : Icons.archive_outlined,
            ),
            color: AppColors.ink,
            iconSize: 18,
          ),
        ],
      ),
    );
  }
}

class _SupplierEditorDialog extends StatefulWidget {
  const _SupplierEditorDialog({this.supplier});

  final Supplier? supplier;

  @override
  State<_SupplierEditorDialog> createState() => _SupplierEditorDialogState();
}

class _SupplierEditorDialogState extends State<_SupplierEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController = TextEditingController(
    text: widget.supplier?.name ?? '',
  );
  late final TextEditingController _contactController = TextEditingController(
    text: widget.supplier?.contactPerson ?? '',
  );
  late final TextEditingController _phoneController = TextEditingController(
    text: widget.supplier?.phone ?? '',
  );
  late final TextEditingController _addressController = TextEditingController(
    text: widget.supplier?.address ?? '',
  );

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      SupplierDraft(
        name: _nameController.text,
        contactPerson: _contactController.text,
        phone: _phoneController.text,
        address: _addressController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.supplier != null;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        editing ? 'Edit Supplier' : 'Add Supplier',
        style: const TextStyle(
          color: AppColors.ink,
          fontSize: AppTextSizes.screenTitle,
          fontWeight: AppFontWeights.bold,
        ),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const ValueKey('supplier-name-field'),
                controller: _nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                style: purchaseFieldTextStyle,
                decoration: purchaseFieldDecoration(label: 'Supplier name'),
                validator: (value) {
                  final name = value?.trim() ?? '';
                  if (name.isEmpty) return 'Supplier name is required.';
                  if (name.length > 160) return 'Supplier name is too long.';
                  return null;
                },
              ),
              const SizedBox(height: 11),
              TextFormField(
                key: const ValueKey('supplier-contact-person-field'),
                controller: _contactController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                style: purchaseFieldTextStyle,
                decoration: purchaseFieldDecoration(
                  label: 'Contact person (optional)',
                ),
                validator: (value) => (value?.trim() ?? '').length > 120
                    ? 'Contact person is too long.'
                    : null,
              ),
              const SizedBox(height: 11),
              TextFormField(
                key: const ValueKey('supplier-phone-field'),
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+()\-\s]')),
                ],
                style: purchaseFieldTextStyle,
                decoration: purchaseFieldDecoration(
                  label: 'Contact number (optional)',
                ),
                validator: (value) => (value?.trim() ?? '').length > 40
                    ? 'Contact number is too long.'
                    : null,
              ),
              const SizedBox(height: 11),
              TextFormField(
                key: const ValueKey('supplier-address-field'),
                controller: _addressController,
                textCapitalization: TextCapitalization.sentences,
                keyboardType: TextInputType.streetAddress,
                minLines: 2,
                maxLines: 2,
                style: purchaseFieldTextStyle,
                decoration: purchaseFieldDecoration(
                  label: 'Address (optional)',
                ),
                validator: (value) => (value?.trim() ?? '').length > 300
                    ? 'Address is too long.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('supplier-save-button'),
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.ink,
          ),
          child: Text(editing ? 'Save Changes' : 'Add Supplier'),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog({required this.securityService});

  final AccountSecurityService securityService;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.securityService.changePassword(
        currentPassword: _currentController.text,
        newPassword: _newController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AccountSecurityException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = 'Unable to update your password. Please try again.',
      );
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  InputDecoration _passwordDecoration({
    required String label,
    required bool obscure,
    required ValueChanged<bool> onToggle,
    String? helperText,
  }) {
    return purchaseFieldDecoration(
      label: label,
      helperText: helperText,
      enabled: !_saving,
      suffixIcon: IconButton(
        onPressed: _saving ? null : () => onToggle(!obscure),
        tooltip: obscure ? 'Show password' : 'Hide password',
        icon: Icon(
          obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          size: 20,
        ),
        color: AppColors.inkSoft,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Change Password',
        style: TextStyle(
          color: AppColors.ink,
          fontSize: AppTextSizes.screenTitle,
          fontWeight: AppFontWeights.bold,
        ),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const ValueKey('current-password-field'),
                controller: _currentController,
                enabled: !_saving,
                obscureText: _obscureCurrent,
                enableSuggestions: false,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                style: purchaseFieldTextStyle,
                decoration: _passwordDecoration(
                  label: 'Current password',
                  obscure: _obscureCurrent,
                  onToggle: (value) => setState(() => _obscureCurrent = value),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Enter your current password.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 11),
              TextFormField(
                key: const ValueKey('new-password-field'),
                controller: _newController,
                enabled: !_saving,
                obscureText: _obscureNew,
                enableSuggestions: false,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                style: purchaseFieldTextStyle,
                decoration: _passwordDecoration(
                  label: 'New password',
                  obscure: _obscureNew,
                  helperText: 'Use at least 6 characters.',
                  onToggle: (value) => setState(() => _obscureNew = value),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Enter a new password.';
                  }
                  if (value.length < 6) {
                    return 'New password must be at least 6 characters.';
                  }
                  if (value == _currentController.text) {
                    return 'New password must be different from current password.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 11),
              TextFormField(
                key: const ValueKey('confirm-password-field'),
                controller: _confirmController,
                enabled: !_saving,
                obscureText: _obscureConfirm,
                enableSuggestions: false,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                style: purchaseFieldTextStyle,
                decoration: _passwordDecoration(
                  label: 'Confirm new password',
                  obscure: _obscureConfirm,
                  onToggle: (value) => setState(() => _obscureConfirm = value),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Confirm your new password.';
                  }
                  if (value != _newController.text) {
                    return 'Passwords do not match.';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: AppTextSizes.caption,
                    fontWeight: AppFontWeights.medium,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('password-save-button'),
          onPressed: _saving ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.ink,
          ),
          child: _saving
              ? const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.ink,
                      ),
                    ),
                    SizedBox(width: 8),
                    Text('Updating...'),
                  ],
                )
              : const Text('Update Password'),
        ),
      ],
    );
  }
}
