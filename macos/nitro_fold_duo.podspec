Pod::Spec.new do |s|
  s.name             = 'nitro_fold_duo'
  s.version          = '0.0.3'
  s.summary          = 'iPhone Duo fold, hinge and vertical bar geometry over Nitro FFI.'
  s.description      = <<-DESC
Native fold, hinge and vertical bar geometry for iPhone Duo over Nitro FFI.
The core is pure Dart with self-registering Apple implementations and no
Flutter SDK dependency, so it runs in DartNative and Flutter hosts.
                       DESC
  s.homepage         = 'https://github.com/Shreemanarjun/nitro_fold_duo'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Shreeman Arjun Sahu' => 'Shreemanarjunsahu@gmail.com' }

  s.source           = { :path => '.' }
  s.source_files = 'Classes/**/*'
  s.platform = :osx, '10.15'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'CLANG_CXX_LANGUAGE_STANDARD' => 'c++17',
    'CLANG_CXX_LIBRARY' => 'libc++',
    'HEADER_SEARCH_PATHS' => '$(inherited) "${PODS_TARGET_SRCROOT}/../src/native" "${PODS_TARGET_SRCROOT}/../src" "${PODS_TARGET_SRCROOT}/../lib/src/generated/cpp"'
  }
  s.swift_version = '5.9'
end
