/// Shared C2C Flutter kit — auth API and common auth UI.
library;

// Auth API
export 'src/api/auth_api.dart';
export 'src/api/models.dart';
export 'src/api/user_cloud_model.dart';

// Constants
export 'constants/apps.dart';
export 'constants/colors.dart';
export 'constants/dimensions.dart';
export 'constants/extras.dart';
export 'constants/validations.dart';

// Auth UI
export 'src/ui/l10n/kit_l10n.dart';
export 'src/ui/screens/c2c_login_view.dart';
export 'src/ui/screens/c2c_maintenance_login_view.dart';
export 'src/ui/screens/c2c_maintenance_profile_setup_view.dart';
export 'src/maintenance/maintenance_api.dart';
export 'src/maintenance/maintenance_role.dart';
export 'src/maintenance/worker_catalog.dart';
export 'src/ui/screens/c2c_forgot_password_view.dart';
export 'src/ui/screens/c2c_sign_up_view.dart';
export 'src/ui/screens/c2c_two_fa_setup_view.dart';
export 'src/ui/screens/c2c_passkey_settings_view.dart';
export 'src/ui/widgets/c2c_app_logo.dart';
export 'src/ui/widgets/c2c_brand_header.dart';
export 'src/ui/widgets/c2c_logo.dart';
export 'src/ui/widgets/custom_app_bar.dart';
export 'src/ui/widgets/custom_button.dart';
export 'src/ui/widgets/custom_message.dart';
export 'src/ui/widgets/custom_section_title.dart';
export 'src/ui/widgets/custom_text_field.dart';
export 'src/ui/widgets/kit_legal_consent.dart';

// Legal
export 'src/legal/privacy_screen.dart';
export 'src/legal/terms_and_condition.dart';
