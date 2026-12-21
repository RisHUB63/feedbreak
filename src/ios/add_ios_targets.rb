# Adds Feedbreak's native Screen Time code and the FocusMonitor
# (DeviceActivity monitor) extension to the Flutter-generated Xcode project.
# Safe to run more than once. Usage: ruby add_ios_targets.rb <path/to/ios>
require 'xcodeproj'

ios = ARGV[0] || 'ios'
project = Xcodeproj::Project.open(File.join(ios, 'Runner.xcodeproj'))
runner = project.targets.find { |t| t.name == 'Runner' }
bundle_id = 'com.feedbreak.app'

runner_group = project.main_group['Runner']
def add_file(group, path)
  group.files.find { |f| f.path == path } || group.new_file(path)
end

# 1. Native sources in the Runner target
%w[FeedbreakPlugin.swift ScreenTimeCore.swift].each do |name|
  ref = add_file(runner_group, name)
  runner.add_file_references([ref]) unless runner.source_build_phase.files_references.include?(ref)
end
add_file(runner_group, 'Runner.entitlements')

# 2. Build settings: iOS 16 (FamilyControls .individual) + entitlements
project.build_configurations.each { |c| c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0' }
runner.build_configurations.each do |c|
  c.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = bundle_id
  c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0'
  c.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'Runner/Runner.entitlements'
end

# 3. FocusMonitor extension target
ext = project.targets.find { |t| t.name == 'FocusMonitor' }
unless ext
  ext = project.new_target(:app_extension, 'FocusMonitor', :ios, '16.0')
  group = project.main_group['FocusMonitor'] || project.main_group.new_group('FocusMonitor', 'FocusMonitor')
  monitor = add_file(group, 'FocusMonitor.swift')
  add_file(group, 'Info.plist')
  add_file(group, 'FocusMonitor.entitlements')
  core = runner_group.files.find { |f| f.path == 'ScreenTimeCore.swift' }
  ext.add_file_references([monitor, core])

  # Embed the extension in the app. It goes right after "Resources", before
  # Flutter's script phases, to avoid Xcode's "Cycle inside Runner" error.
  embed = runner.new_copy_files_build_phase('Embed Foundation Extensions')
  embed.symbol_dst_subfolder_spec = :plug_ins
  bf = embed.add_file_reference(ext.product_reference)
  bf.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
  runner.build_phases.delete(embed)
  idx = runner.build_phases.index(runner.resources_build_phase) || runner.build_phases.size - 1
  runner.build_phases.insert(idx + 1, embed)
  runner.add_dependency(ext)
end

# Settings are (re)applied on every run.
ext.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['PRODUCT_BUNDLE_IDENTIFIER'] = "#{bundle_id}.FocusMonitor"
  s['INFOPLIST_FILE'] = 'FocusMonitor/Info.plist'
  s['CODE_SIGN_ENTITLEMENTS'] = 'FocusMonitor/FocusMonitor.entitlements'
  s['SWIFT_VERSION'] = '5.0'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0'
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['MARKETING_VERSION'] = '1.0'
  s['CURRENT_PROJECT_VERSION'] = '1'
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['SKIP_INSTALL'] = 'YES'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
end


project.save
puts 'Feedbreak iOS targets ready'
