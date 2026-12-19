import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/app_user.dart';
import '../../services/profile_photo_repository.dart';
import '../../services/user_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/inventory_formatters.dart';
import '../../widgets/app_background.dart';

/// Picks a local profile image and returns its bytes.
typedef ProfileImagePicker = Future<Uint8List?> Function();

enum _ProfilePhotoAction { choose, remove }

/// Customer profile and account settings.
///
/// The layout follows the reference profile composition: a warm hero card with
/// the account identity, followed by a rounded details sheet containing the
/// editable contact information and account rows.
class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({
    super.key,
    required this.user,
    required this.repository,
    required this.onLogout,
    this.onUserUpdated,
    this.photoRepository,
    this.pickImage,
  });

  final AppUser user;
  final UserRepository repository;
  final Future<void> Function() onLogout;
  final ValueChanged<AppUser>? onUserUpdated;

  /// Uploader override used by tests. Production uses Cloudinary.
  final ProfilePhotoRepository? photoRepository;

  /// Image picker override used by tests. Production opens the gallery.
  final ProfileImagePicker? pickImage;

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _contactController = TextEditingController();
  late final ProfilePhotoRepository _photoRepository =
      widget.photoRepository ?? CloudinaryProfilePhotoRepository();
  bool _editing = false;
  bool _saving = false;
  Uint8List? _pendingPhotoBytes;
  bool _removePhoto = false;
  late AppUser _user = widget.user;

  String get _shortAccountId {
    final compact = _user.uid
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        .toUpperCase();
    if (compact.isEmpty) return 'NO-ID';
    return compact.length <= 8 ? compact : compact.substring(0, 8);
  }

  @override
  void initState() {
    super.initState();
    _nameController.text = _user.fullName;
    _contactController.text = _user.contactNumber ?? '';
  }

  @override
  void didUpdateWidget(covariant CustomerProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.uid != widget.user.uid ||
        oldWidget.user.fullName != widget.user.fullName ||
        oldWidget.user.contactNumber != widget.user.contactNumber) {
      _user = widget.user;
      _nameController.text = _user.fullName;
      _contactController.text = _user.contactNumber ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _copyAccountId() async {
    await Clipboard.setData(ClipboardData(text: _user.uid));
    _message('Account ID copied.');
  }

  void _startEditing() {
    setState(() {
      _editing = true;
      _pendingPhotoBytes = null;
      _removePhoto = false;
    });
  }

  void _cancelEditing() {
    FocusScope.of(context).unfocus();
    _formKey.currentState?.reset();
    setState(() {
      _editing = false;
      _pendingPhotoBytes = null;
      _removePhoto = false;
      _nameController.text = _user.fullName;
      _contactController.text = _user.contactNumber ?? '';
    });
  }

  Future<Uint8List?> _pickImageFromGallery() async {
    try {
      // Let the platform picker choose the image without extra processing;
      // Cloudinary handles storage, and desktop platforms ignore resize options.
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );
      if (picked == null) return null;
      return await picked.readAsBytes();
    } catch (error, stackTrace) {
      debugPrint('Profile image picker failed: $error');
      // If the platform picker fails (for example, a plugin registration or
      // photo-picker issue), fall back to the native file chooser. This uses a
      // separate platform channel, so it still works when image_picker cannot
      // open a gallery.
      if (kIsWeb) {
        Error.throwWithStackTrace(error, stackTrace);
      }
      const images = XTypeGroup(
        label: 'Images',
        extensions: [
          'jpg',
          'jpeg',
          'png',
          'webp',
          'bmp',
          'gif',
          'heic',
          'heif',
        ],
      );
      final file = await openFile(acceptedTypeGroups: const [images]);
      if (file == null) return null;
      return file.readAsBytes();
    }
  }

  Future<void> _pickProfilePhoto() async {
    if (!_editing || _saving) return;
    try {
      final bytes = await (widget.pickImage ?? _pickImageFromGallery)();
      if (bytes == null || bytes.isEmpty) return;
      if (!mounted) return;
      setState(() {
        _pendingPhotoBytes = bytes;
        _removePhoto = false;
      });
    } on MissingPluginException {
      _message(
        'The photo picker is not ready. Fully restart the app and try again.',
      );
    } on PlatformException catch (error) {
      debugPrint('Profile image picker failed: $error');
      _message(
        error.code == 'photo_access_denied'
            ? 'Photo access was denied. Allow photo access in Settings.'
            : 'The photo could not be opened. Please choose a JPG or PNG image.',
      );
    } catch (_) {
      _message(
        'The photo could not be opened. Please choose a JPG or PNG image.',
      );
    }
  }

  Future<void> _openPhotoActions() async {
    if (!_editing || _saving) return;
    final hasPhoto =
        _pendingPhotoBytes != null || (!_removePhoto && _user.hasPhoto);
    if (!hasPhoto) {
      await _pickProfilePhoto();
      return;
    }

    final action = await showModalBottomSheet<_ProfilePhotoAction>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const ValueKey('profile-photo-choose'),
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppColors.inkSoft,
              ),
              title: const Text(
                'Choose from gallery',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
              onTap: () =>
                  Navigator.pop(sheetContext, _ProfilePhotoAction.choose),
            ),
            ListTile(
              key: const ValueKey('profile-photo-remove'),
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.danger,
              ),
              title: const Text(
                'Remove photo',
                style: TextStyle(
                  color: AppColors.danger,
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
              onTap: () =>
                  Navigator.pop(sheetContext, _ProfilePhotoAction.remove),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == _ProfilePhotoAction.remove) {
      _removeProfilePhoto();
    } else {
      await _pickProfilePhoto();
    }
  }

  void _removeProfilePhoto() {
    if (!_editing || _saving) return;
    setState(() {
      _pendingPhotoBytes = null;
      _removePhoto = true;
    });
  }

  Future<void> _save() async {
    if (!_editing || _saving) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    try {
      String? nextPhotoUrl = _removePhoto ? null : _user.photoUrl;
      final pending = _pendingPhotoBytes;
      if (pending != null) {
        nextPhotoUrl = await _photoRepository.uploadProfilePhoto(
          uid: _user.uid,
          bytes: pending,
        );
      }

      final updated = await widget.repository.updateProfile(
        uid: _user.uid,
        fullName: _nameController.text,
        contactNumber: _contactController.text,
        photoUrl: nextPhotoUrl,
        removePhoto: nextPhotoUrl == null,
      );
      if (!mounted) return;
      setState(() {
        _user = updated;
        _editing = false;
        _saving = false;
        _pendingPhotoBytes = null;
        _removePhoto = false;
        _nameController.text = updated.fullName;
        _contactController.text = updated.contactNumber ?? '';
      });
      widget.onUserUpdated?.call(updated);
      _message('Profile updated.');
    } on UserProfileException catch (error) {
      _message(error.message);
    } catch (_) {
      _message('Your profile could not be updated. Please try again.');
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.14),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.logout_rounded,
                    color: AppColors.danger,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Log out?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.screenTitle,
                    fontWeight: AppFontWeights.bold,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'You will be signed out of your account. Any items '
                  'currently in your cart will be cleared.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: AppColors.surfaceMuted,
                          foregroundColor: AppColors.ink,
                          side: BorderSide.none,
                          minimumSize: const Size(0, 48),
                          textStyle: const TextStyle(
                            fontSize: AppTextSizes.body,
                            fontWeight: AppFontWeights.semiBold,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.danger,
                          foregroundColor: AppColors.surface,
                          minimumSize: const Size(0, 48),
                          textStyle: const TextStyle(
                            fontSize: AppTextSizes.body,
                            fontWeight: AppFontWeights.semiBold,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Log out'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (shouldLogout != true) return;
    await widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: Form(
              key: _formKey,
              child: ListView(
                key: const ValueKey('profile-scroll'),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
                children: [
                  _ProfileHeroCard(
                    user: _user,
                    shortAccountId: _shortAccountId,
                    onCopyAccountId: _copyAccountId,
                    editing: _editing,
                    pendingPhotoBytes: _pendingPhotoBytes,
                    removePhoto: _removePhoto,
                    onPickPhoto: _openPhotoActions,
                  ),
                  const SizedBox(height: 12),
                  _ProfileDetailsSheet(
                    user: _user,
                    nameController: _nameController,
                    contactController: _contactController,
                    editing: _editing,
                    saving: _saving,
                    onEdit: _startEditing,
                    onCancel: _cancelEditing,
                    onSave: _save,
                    onLogout: _confirmLogout,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({
    required this.user,
    required this.shortAccountId,
    required this.onCopyAccountId,
    required this.editing,
    required this.pendingPhotoBytes,
    required this.removePhoto,
    required this.onPickPhoto,
  });

  final AppUser user;
  final String shortAccountId;
  final VoidCallback onCopyAccountId;
  final bool editing;
  final Uint8List? pendingPhotoBytes;
  final bool removePhoto;
  final VoidCallback onPickPhoto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
      decoration: BoxDecoration(
        color: AppColors.taupeSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'My profile',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.screenTitle,
                    fontWeight: AppFontWeights.bold,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('profile-account-qr'),
                onPressed: onCopyAccountId,
                tooltip: 'Copy account ID',
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.taupeWash,
                  foregroundColor: AppColors.ink,
                  fixedSize: const Size(46, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.qr_code_2_rounded, size: 24),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Center(
            child: _AvatarTile(
              initials: user.initials,
              photoUrl: removePhoto ? null : user.photoUrl,
              pendingBytes: pendingPhotoBytes,
              editing: editing,
              onTap: editing ? onPickPhoto : null,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            user.fullName,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.cardTitle,
              fontWeight: AppFontWeights.bold,
              letterSpacing: -0.2,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: InkWell(
              onTap: onCopyAccountId,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.badge_outlined,
                      size: 14,
                      color: AppColors.ink.withValues(alpha: 0.72),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      shortAccountId,
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.caption,
                        fontWeight: AppFontWeights.medium,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(
                      Icons.content_copy_rounded,
                      size: 12,
                      color: AppColors.ink.withValues(alpha: 0.6),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarTile extends StatelessWidget {
  const _AvatarTile({
    required this.initials,
    required this.photoUrl,
    required this.pendingBytes,
    required this.editing,
    this.onTap,
  });

  final String initials;
  final String? photoUrl;
  final Uint8List? pendingBytes;
  final bool editing;
  final VoidCallback? onTap;

  Widget _fallback() {
    return Text(
      initials,
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: AppTextSizes.screenTitle,
        fontWeight: AppFontWeights.bold,
        letterSpacing: -0.5,
      ),
    );
  }

  Widget _photo() {
    final bytes = pendingBytes;
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Center(child: _fallback()),
      );
    }
    final url = photoUrl;
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Center(child: _fallback()),
      );
    }
    return Center(child: _fallback());
  }

  @override
  Widget build(BuildContext context) {
    final avatar = SizedBox(
      width: 150,
      height: 150,
      child: Stack(
        children: [
          Positioned(
            left: 10,
            top: 10,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.taupe,
                borderRadius: BorderRadius.circular(28),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            right: 10,
            bottom: 10,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Container(color: AppColors.accent, child: _photo()),
            ),
          ),
          if (editing)
            Positioned(
              right: 4,
              bottom: 4,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.photo_camera_rounded,
                  size: 19,
                  color: AppColors.ink,
                ),
              ),
            ),
        ],
      ),
    );

    if (onTap == null) return avatar;
    return Tooltip(
      message: 'Add or change profile photo',
      child: InkWell(
        key: const ValueKey('profile-photo-button'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: avatar,
      ),
    );
  }
}

class _ProfileDetailsSheet extends StatelessWidget {
  const _ProfileDetailsSheet({
    required this.user,
    required this.nameController,
    required this.contactController,
    required this.editing,
    required this.saving,
    required this.onEdit,
    required this.onCancel,
    required this.onSave,
    required this.onLogout,
  });

  final AppUser user;
  final TextEditingController nameController;
  final TextEditingController contactController;
  final bool editing;
  final bool saving;
  final VoidCallback onEdit;
  final VoidCallback onCancel;
  final VoidCallback onSave;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.inkSoft.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Icon(
              Icons.keyboard_arrow_up_rounded,
              color: AppColors.inkSoft.withValues(alpha: 0.8),
              size: 24,
            ),
          ),
          const SizedBox(height: 4),
          _EditableProfileTile(
            fieldKey: const ValueKey('profile-full-name'),
            icon: Icons.person_outline_rounded,
            iconBackground: AppColors.accent,
            iconColor: AppColors.ink,
            label: 'Full name',
            hint: 'Your full name',
            controller: nameController,
            enabled: editing && !saving,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: (value) {
              if ((value?.trim() ?? '').isEmpty) {
                return 'Enter your full name';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          _EditableProfileTile(
            fieldKey: const ValueKey('profile-contact'),
            icon: Icons.phone_outlined,
            iconBackground: AppColors.taupe,
            iconColor: AppColors.ink,
            label: 'Phone number',
            hint: 'Add a contact number',
            controller: contactController,
            enabled: editing && !saving,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            validator: (value) {
              final contact = value?.trim() ?? '';
              if (contact.length > 40) {
                return 'Contact number is too long';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          _ReadOnlyProfileTile(
            key: const ValueKey('profile-email'),
            icon: Icons.mail_outline_rounded,
            iconBackground: AppColors.accent,
            iconColor: AppColors.ink,
            label: 'Email address',
            value: user.email.isEmpty ? 'Not set' : user.email,
            valueIcon: Icons.alternate_email_rounded,
          ),
          const SizedBox(height: 18),
          Divider(color: AppColors.taupe, height: 1),
          const SizedBox(height: 16),
          const Text(
            'Account information',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.sectionHeader,
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
          const SizedBox(height: 10),
          _AccountInfoRow(label: 'Role', value: user.role.label),
          _AccountInfoRow(
            label: 'Member since',
            value: user.createdAt == null
                ? 'Not available'
                : formatMovementDate(user.createdAt!),
          ),
          _AccountInfoRow(label: 'Account ID', value: user.uid, mono: true),
          const SizedBox(height: 16),
          if (!editing) ...[
            FilledButton.icon(
              key: const ValueKey('profile-edit'),
              onPressed: saving ? null : onEdit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.ink,
                minimumSize: const Size.fromHeight(52),
                textStyle: const TextStyle(
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.semiBold,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.edit_outlined, size: 19),
              label: const Text('Edit Details'),
            ),
          ] else ...[
            FilledButton(
              key: const ValueKey('profile-save'),
              onPressed: saving ? null : onSave,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.ink,
                disabledBackgroundColor: AppColors.accentDeep.withValues(
                  alpha: 0.5,
                ),
                minimumSize: const Size.fromHeight(52),
                textStyle: const TextStyle(
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.semiBold,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save Changes'),
            ),
            const SizedBox(height: 6),
            TextButton(
              key: const ValueKey('profile-cancel-edit'),
              onPressed: saving ? null : onCancel,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.inkSoft,
                minimumSize: const Size.fromHeight(44),
                textStyle: const TextStyle(
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
              child: const Text('Cancel'),
            ),
          ],
          const SizedBox(height: 10),
          _LogoutTile(onTap: saving ? null : onLogout),
        ],
      ),
    );
  }
}

class _EditableProfileTile extends StatelessWidget {
  const _EditableProfileTile({
    required this.fieldKey,
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.label,
    required this.hint,
    required this.controller,
    required this.enabled,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.validator,
  });

  final Key fieldKey;
  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _IconBubble(
          icon: icon,
          background: iconBackground,
          foreground: iconColor,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.medium,
                ),
              ),
              const SizedBox(height: 2),
              TextFormField(
                key: fieldKey,
                controller: controller,
                enabled: enabled,
                style: TextStyle(
                  color: enabled ? AppColors.ink : AppColors.inkSoft,
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.medium,
                ),
                cursorColor: AppColors.accentDeep,
                keyboardType: keyboardType,
                textInputAction: textInputAction,
                textCapitalization: textCapitalization,
                validator: validator,
                onTapOutside: (_) => FocusScope.of(context).unfocus(),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.only(bottom: 7, top: 2),
                  hintText: hint,
                  hintStyle: const TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
                  ),
                  border: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.ink, width: 1.5),
                  ),
                  disabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  errorBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.danger),
                  ),
                  focusedErrorBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.danger, width: 1.5),
                  ),
                  errorStyle: const TextStyle(
                    color: AppColors.danger,
                    fontSize: AppTextSizes.caption,
                    fontWeight: AppFontWeights.medium,
                  ),
                  errorMaxLines: 2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReadOnlyProfileTile extends StatelessWidget {
  const _ReadOnlyProfileTile({
    super.key,
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.valueIcon,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String label;
  final String value;
  final IconData valueIcon;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _IconBubble(
          icon: icon,
          background: iconBackground,
          foreground: iconColor,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.medium,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Icon(
                    valueIcon,
                    size: 13,
                    color: AppColors.inkSoft.withValues(alpha: 0.85),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.body,
                        fontWeight: AppFontWeights.medium,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 13,
                    color: AppColors.inkSoft.withValues(alpha: 0.8),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IconBubble extends StatelessWidget {
  const _IconBubble({
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, color: foreground, size: 21),
    );
  }
}

class _AccountInfoRow extends StatelessWidget {
  const _AccountInfoRow({
    required this.label,
    required this.value,
    this.mono = false,
  });

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.caption,
                fontWeight: AppFontWeights.medium,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: AppTextSizes.caption,
                fontFamily: mono ? 'monospace' : null,
                fontWeight: AppFontWeights.medium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LogoutTile extends StatelessWidget {
  const _LogoutTile({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('profile-logout'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  size: 18,
                  color: AppColors.danger,
                ),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Text(
                  'Log Out',
                  style: TextStyle(
                    color: AppColors.danger,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.inkSoft,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
