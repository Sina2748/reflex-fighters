/// Which environment this build is for: dev, qa or prod.
///
/// Set at build time with `--dart-define=ENV=qa`. Defaults to dev, which is
/// what you get when you run the game on your own computer.
const String appEnv = String.fromEnvironment('ENV', defaultValue: 'dev');

bool get isProd => appEnv == 'prod';
