/// Set with: flutter run --dart-define=API_URL=https://api.yourdomain.com
const apiBaseUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:4000');

/// The web app, used for the client's invoice link (`WEB_URL/i/TOKEN`).
/// Set with: --dart-define=WEB_URL=https://app.yourdomain.com
const webBaseUrl = String.fromEnvironment('WEB_URL', defaultValue: 'http://localhost:5180');
