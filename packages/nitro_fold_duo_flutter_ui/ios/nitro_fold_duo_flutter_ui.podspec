Pod::Spec.new do |s|
  s.name             = 'nitro_fold_duo_flutter_ui'
  s.version          = '0.0.1'
  s.summary          = 'Flutter widgets and Liquid Glass platform views for nitro_fold_duo.'
  s.description      = <<-DESC
Flutter widgets, fold-aware layout and native Liquid Glass platform views for
nitro_fold_duo, re-exporting the pure-Dart core package.
                       DESC
  s.homepage         = 'https://github.com/Shreemanarjun/nitro_fold_duo'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Shreeman Arjun Sahu' => 'Shreemanarjunsahu@gmail.com' }

  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.dependency 'nitro_fold_duo'
  s.platform         = :ios, '13.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version    = '5.9'
end
