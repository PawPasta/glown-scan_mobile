class ApiEndpoints {
  ApiEndpoints._();

  static const register = '/auth/register';
  static const verifyEmail = '/auth/verify-email';
  static const loginMobile = '/auth/mobile/login';
  static const resendEmailVerification = '/auth/verify-email/resend';
  static const checkEmailVerification = '/auth/verify-email/check';
  static const requestPasswordReset = '/auth/password/reset/request';
  static const resendPasswordReset = '/auth/password/reset/resend';
  static const checkPasswordReset = '/auth/password/reset/check';
  static const confirmPasswordReset = '/auth/password/reset/confirm';
  static const changePassword = '/auth/password/change';
  static const refresh = '/auth/refresh';
  static const logout = '/auth/logout';
  static const firebaseLogin = '/auth/firebase/mobile/login';
  static const profile = '/auth/profile';
  static const avatarUploadIntent = '/auth/profile/avatar/upload-intent';
  static const avatarConfirm = '/auth/profile/avatar/confirm';
  static const skinAnalysisUploadIntent = '/skin-analysis/upload-intent';
  static const skinAnalysisConsentInfo = '/skin-analysis/consent-info';
  static const skinAnalysisAnalyze = '/skin-analysis/analyze';
  static const skinAssessmentCurrent = '/skin-assessments/current';
  static const skinAnalysis = '/skin-analysis';
  static const recommendationsMe = '/recommendations/me';
  static const routines = '/routines';
  static const routineCurrent = '/routines/current';
  static const notificationPreferences = '/notification-preferences';
  static const notifications = '/notifications';
  static const products = '/products';
  static const deviceMe = '/devices/me';
  static const accountEntitlements = '/account/entitlements';
}
