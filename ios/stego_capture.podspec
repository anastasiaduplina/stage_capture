#
# Run `pod lib lint stego_capture.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'stego_capture'
  s.version          = '0.0.1'
  s.summary          = 'Screenshot detection and gallery overwrite for Flutter.'
  s.description      = <<-DESC
Flutter plugin for system screenshot detection, programmatic widget capture,
and in-place gallery image overwrite on Android and iOS.
  DESC
  s.homepage         = 'https://example.com'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Anastasia Duplina' => 'anastasiaduplina@yandex.ru' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '14.0'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386'
  }
  s.swift_version = '5.9'
end
