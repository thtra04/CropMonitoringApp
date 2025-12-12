import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  // Scopes required for Earth Engine
  static const List<String> _scopes = [
    'email',
    'https://www.googleapis.com/auth/earthengine',
    'https://www.googleapis.com/auth/devstorage.read_only',
  ];

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: _scopes,
    // On Android, the clientId is ignored and the google-services.json or SHA-1 is used.
    // We keep it here for reference or other platforms.
    // clientId: '456043831306-lfmmq6m571dfl88a24kr9fvn1od3qss1.apps.googleusercontent.com',
  );

  GoogleSignInAccount? _currentUser;
  String? _accessToken;

  GoogleSignInAccount? get currentUser => _currentUser;
  String? get accessToken => _accessToken;

  Future<GoogleSignInAccount?> signIn() async {
    try {
      final GoogleSignInAccount? account = await _googleSignIn.signIn();
      if (account != null) {
        _currentUser = account;
        final GoogleSignInAuthentication auth = await account.authentication;
        _accessToken = auth.accessToken;
      }
      return account;
    } catch (error) {
      // print('Sign in failed: $error');
      return null;
    }
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
      // _currentUser = null; // Already nullified below? No, wait.
      // _accessToken = null;
    } catch (e) {
      // print('Error signing out: $e');
    }
    _currentUser = null;
    _accessToken = null;
  }

  // Silent sign in to check if user is already logged in
  Future<GoogleSignInAccount?> signInSilently() async {
    try {
      final GoogleSignInAccount? account = await _googleSignIn.signInSilently();
      if (account != null) {
        _currentUser = account;
        final GoogleSignInAuthentication auth = await account.authentication;
        _accessToken = auth.accessToken;
      }
      return account;
    } catch (error) {
      // print('Silent sign in failed: $error');
      return null;
    }
  }
}
