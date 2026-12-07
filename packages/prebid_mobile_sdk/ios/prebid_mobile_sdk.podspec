#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint prebid_mobile_sdk.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'prebid_mobile_sdk'
  s.version          = '1.1.0'
  s.summary          = 'Flutter plugin for the Prebid Mobile SDK.'
  s.description      = <<-DESC
A Flutter plugin that wraps the Prebid Mobile SDK for Android and
iOS: banner, interstitial, rewarded, native, multiformat and in-stream video
ads, targeting and privacy.
                       DESC
  s.homepage         = 'https://github.com/prebid/prebid-mobile-flutter'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Prebid Mobile Flutter contributors' => 'https://github.com/prebid/prebid-mobile-flutter/graphs/contributors' }
  s.source           = { :path => '.' }
  # Shared with the Swift Package (ios/prebid_mobile_sdk/) so CocoaPods and SPM
  # build the same sources: the plugin's Swift and the Objective-C bridge that
  # Pigeon's Native Interop (FFIgen) generates in prebid_mobile_sdk_objc_gen/.
  s.source_files = 'prebid_mobile_sdk/Sources/{prebid_mobile_sdk,prebid_mobile_sdk_objc_gen}/**/*.{swift,h,m}'
  # The bridge's header is a copy of the module's Swift header with the same
  # include guard: public, the umbrella header would include it first and
  # hide the real one (PrebidMobileSdkPlugin) from the app.
  s.private_header_files = 'prebid_mobile_sdk/Sources/prebid_mobile_sdk_objc_gen/*.h'
  s.resource_bundles = {
    'prebid_mobile_sdk_privacy' => ['prebid_mobile_sdk/Sources/prebid_mobile_sdk/Resources/PrivacyInfo.xcprivacy']
  }
  s.dependency 'Flutter'
  s.dependency 'PrebidMobile', '~> 3.4', '>= 3.4.1'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
