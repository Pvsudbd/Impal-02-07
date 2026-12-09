import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../../core/widgets/unfocus_on_tap.dart';
import '../../common_widgets/desktop_mobile_form_popup.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import 'models/user_profile_model.dart';
import 'widgets/profile_text_field.dart';

// Aliases for backwards compatibility with Figma exports
typedef EditProfile = EditProfilePage;
typedef EditProfileScreen = EditProfilePage;

/// Full Edit Profile form screen.
///
/// Features:
/// - Avatar photo preview with coral ring and floating camera badge
/// - "Change Profile Picture" action with modal picker
/// - Standardized input fields (Full Name, NIM, Major & Campus, Official Campus Email with Verified pill,
///   WhatsApp Number, Group Role, Bio/Status multi-line)
/// - Information notice banner about SSO synchronization
/// - Save Changes button with anti-double submit and PopUpPemberitahuan
class EditProfilePage extends StatefulWidget {
  final UserProfileModel currentProfile;
  final ValueChanged<UserProfileModel>? onProfileSaved;
  final VoidCallback? onBack;

  const EditProfilePage({
    super.key,
    required this.currentProfile,
    this.onProfileSaved,
    this.onBack,
  });

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final TextEditingController _fullNameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _bioController;

  bool _isSubmitting = false;

  String? _nameError;
  String? _emailError;
  String? _phoneError;
  String? _bioError;

  @override
  void initState() {
    super.initState();
    final p = widget.currentProfile;
    _fullNameController = TextEditingController(text: p.fullName);
    _emailController = TextEditingController(text: p.email);
    _phoneController = TextEditingController(text: p.phoneNumber);
    _bioController = TextEditingController(text: p.bio);
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  String? _validateFullName(String val) {
    final trimmed = val.trim();
    if (trimmed.isEmpty) {
      return 'Full name cannot be empty.';
    }
    if (trimmed.length < 2) {
      return 'Full name must be at least 2 characters.';
    }
    if (trimmed.length > 70) {
      return 'Full name cannot exceed 70 characters.';
    }
    if (!RegExp(r"^[a-zA-Z\s.'-]+$").hasMatch(trimmed)) {
      return 'Full name can only contain letters and standard punctuation.';
    }
    return null;
  }

  String? _validateEmail(String val) {
    final trimmed = val.trim();
    if (trimmed.isEmpty) {
      return 'Email address cannot be empty.';
    }
    if (!RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$').hasMatch(trimmed)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  String? _validatePhone(String val) {
    final trimmed = val.trim();
    if (trimmed.isEmpty) {
      return 'Phone number cannot be empty.';
    }
    // Block any letters immediately
    if (RegExp(r'[a-zA-Z]').hasMatch(trimmed)) {
      return 'Phone number cannot contain letters.';
    }
    // Allowed characters: digits, optional leading +, space, hyphen, parentheses
    if (!RegExp(r'^\+?[0-9\s\-()]+$').hasMatch(trimmed)) {
      return 'Phone number contains invalid characters.';
    }
    // Check numeric digit length (standard 9 to 15 digits)
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 9 || digits.length > 15) {
      return 'Phone number must be between 9 and 15 digits (e.g., 08123456789).';
    }
    return null;
  }

  String? _validateBio(String val) {
    final trimmed = val.trim();
    if (trimmed.length > 250) {
      return 'Bio/Status cannot exceed 250 characters (current: ${trimmed.length}).';
    }
    return null;
  }

  void _showChangePhotoModal() {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.bgPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Padding(
          padding: EdgeInsets.all(context.rSpacing(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Change Profile Photo',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: context.rFont(18, min: 16, max: 20),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textMuted,
                      size: 20,
                    ),
                  ),
                ],
              ),
              SizedBox(height: context.rSpacing(12)),
              _buildPhotoOptionTile(
                context,
                icon: Icons.photo_camera_outlined,
                accentColor: AppColors.primaryAccent,
                label: 'Take Photo with Camera',
                onTap: () {
                  Navigator.pop(ctx);
                  UserProfileRepository().updateAvatar('avatar://camera');
                  PopUpPemberitahuan.profilePictureUpdated(context);
                },
              ),
              SizedBox(height: context.rSpacing(10)),
              _buildPhotoOptionTile(
                context,
                icon: Icons.photo_library_outlined,
                accentColor: const Color(0xFF5B93FF),
                label: 'Choose from Gallery',
                onTap: () {
                  Navigator.pop(ctx);
                  UserProfileRepository().updateAvatar('avatar://gallery');
                  PopUpPemberitahuan.profilePictureUpdated(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoOptionTile(
    BuildContext context, {
    required IconData icon,
    required Color accentColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.bgCard,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: context.rSpacing(14),
              vertical: context.rSpacing(10),
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.borderSubtle.withValues(alpha: 0.7),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: accentColor, size: 20),
                ),
                SizedBox(width: context.rSpacing(12)),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: context.rFont(13.5, min: 12, max: 15),
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleSave() async {
    if (_isSubmitting) return;

    final name = _fullNameController.text;
    final email = _emailController.text;
    final phone = _phoneController.text;
    final bio = _bioController.text;

    if (name.trim() == widget.currentProfile.fullName.trim() &&
        email.trim() == widget.currentProfile.email.trim() &&
        phone.trim() == widget.currentProfile.phoneNumber.trim() &&
        bio.trim() == widget.currentProfile.bio.trim()) {
      Navigator.of(context).pop();
      return;
    }

    final nameErr = _validateFullName(name);
    final emailErr = _validateEmail(email);
    final phoneErr = _validatePhone(phone);
    final bioErr = _validateBio(bio);

    setState(() {
      _nameError = nameErr;
      _emailError = emailErr;
      _phoneError = phoneErr;
      _bioError = bioErr;
    });

    final firstError = nameErr ?? emailErr ?? phoneErr ?? bioErr;
    if (firstError != null) {
      PopUpPemberitahuan.warning(
        context,
        title: 'Validation Error',
        message: firstError,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    await Future.delayed(const Duration(milliseconds: 300));

    final updated = widget.currentProfile.copyWith(
      fullName: name.trim(),
      email: email.trim(),
      phoneNumber: phone.trim(),
      bio: bio.trim(),
    );

    if (mounted) {
      setState(() => _isSubmitting = false);
      PopUpPemberitahuan.profileUpdated(context);
      widget.onProfileSaved?.call(updated);
      Navigator.of(context).pop(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    final formContent = CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            context.rSpacing(20),
            context.rSpacing(14),
            context.rSpacing(20),
            context.rSpacing(40),
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // 1. Top Bar: Back button and left-aligned Title
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (!DesktopMobileFormPopupScope.isPopupContext(context)) ...[
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: widget.onBack ??
                            () => Navigator.of(context).maybePop(),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.bgCard,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.borderSubtle,
                              width: 1,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      'Edit Profile',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: context.rFont(22, min: 18, max: 26),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (DesktopMobileFormPopupScope.isPopupContext(context)) ...[
                    const SizedBox(width: 8),
                    DesktopPopupCloseButton(onClose: widget.onBack),
                  ],
                ],
              ),
              SizedBox(height: context.rSpacing(20)),

              // 2. Avatar Photo with Floating Camera Badge
              Center(
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 94,
                          height: 94,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF2E3440),
                            border: Border.all(
                              color: AppColors.primary,
                              width: 2.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.25),
                                blurRadius: 14,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            widget.currentProfile.initials,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: context.rFont(28, min: 24, max: 32),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: _showChangePhotoModal,
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.bgCard,
                                    width: 2,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x40000000),
                                      blurRadius: 4,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: context.rSpacing(10)),
                    InkWell(
                      onTap: _showChangePhotoModal,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          'Change Profile Picture',
                          style: TextStyle(
                            color: AppColors.primaryAccent,
                            fontSize: context.rFont(12.5, min: 11.5, max: 14),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: context.rSpacing(20)),

              // 3. Form Field 1: Full Name
              ProfileTextField(
                label: 'Full Name',
                hintText: 'Enter full name...',
                controller: _fullNameController,
                textInputAction: TextInputAction.next,
                errorText: _nameError,
                onChanged: (val) {
                  if (_nameError != null) {
                    setState(() => _nameError = _validateFullName(val));
                  }
                },
              ),
              SizedBox(height: context.rSpacing(14)),

              // 4. Form Field 2: Email with Verified pill
              ProfileTextField(
                label: 'Email',
                hintText: 'Enter email address...',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                errorText: _emailError,
                onChanged: (val) {
                  if (_emailError != null) {
                    setState(() => _emailError = _validateEmail(val));
                  }
                },
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF064E3B).withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.6),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_rounded,
                        size: 11,
                        color: Color(0xFF34D399),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'Verified',
                        style: TextStyle(
                          color: const Color(0xFF34D399),
                          fontSize: context.rFont(9.5, min: 8.5, max: 11),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: context.rSpacing(14)),

              // 5. Form Field 3: WhatsApp / Mobile Number
              ProfileTextField(
                label: 'WhatsApp / Mobile Number',
                hintText: 'Enter WhatsApp or mobile number...',
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-\s()]')),
                ],
                errorText: _phoneError,
                onChanged: (val) {
                  if (_phoneError != null) {
                    setState(() => _phoneError = _validatePhone(val));
                  }
                },
              ),
              SizedBox(height: context.rSpacing(14)),

              // 6. Form Field 4: Status / Bio
              ProfileTextField(
                label: 'Status / Bio',
                hintText: 'Add status or bio...',
                controller: _bioController,
                maxLines: 3,
                errorText: _bioError,
                onChanged: (val) {
                  if (_bioError != null) {
                    setState(() => _bioError = _validateBio(val));
                  }
                },
              ),
              SizedBox(height: context.rSpacing(16)),
            ]),
          ),
        ),
      ],
    );

    final stickyFooter = SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          context.rSpacing(20),
          context.rSpacing(10),
          context.rSpacing(20),
          context.rSpacing(14),
        ),
        decoration: const BoxDecoration(
          color: AppColors.bgPrimary,
          border: Border(
            top: BorderSide(color: AppColors.borderSubtle, width: 0.8),
          ),
        ),
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            key: const ValueKey('save_profile_button'),
            onPressed: _isSubmitting ? null : _handleSave,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor:
                  AppColors.primary.withValues(alpha: 0.6),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isSubmitting) ...[
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Text(
                  'Save Changes',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: context.rFont(14.5, min: 13, max: 16),
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final wrapped = UnfocusOnTap(
      child: Column(
        children: [
          Expanded(child: formContent),
          stickyFooter,
        ],
      ),
    );

    if (isMobile) {
      return Scaffold(
        backgroundColor: AppColors.bgPrimary,
        body: SafeArea(top: true, bottom: false, child: wrapped),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF1E222B),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 410, maxHeight: 844),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.bgPrimary,
                  borderRadius: BorderRadius.circular(36),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x8C000000),
                      blurRadius: 40,
                      offset: Offset(0, 20),
                    ),
                  ],
                ),
                child: wrapped,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
