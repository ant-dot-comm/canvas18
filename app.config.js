// Extends app.json with settings that come from environment variables.
// The Google sign-in plugin needs the reversed iOS client ID as a URL scheme,
// e.g. com.googleusercontent.apps.1234-abcd. It is added only once it is set.
module.exports = ({ config }) => {
  const plugins = [...(config.plugins ?? [])];
  const iosUrlScheme = process.env.EXPO_PUBLIC_GOOGLE_IOS_URL_SCHEME;
  if (iosUrlScheme) {
    plugins.push(['@react-native-google-signin/google-signin', { iosUrlScheme }]);
  }
  return { ...config, plugins };
};
