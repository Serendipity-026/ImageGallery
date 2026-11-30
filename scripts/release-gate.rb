#!/usr/bin/env ruby
# frozen_string_literal: true
#
# scripts/release-gate.rb
# V6.95.0: Release pipeline 静态门禁 (audit item C6)
#
# 这是 bug-scan.py 的姊妹脚本。作用域完全不同:
#   - bug-scan.py: 扫 ImageGallery/**/*.swift 的源码 bug pattern (try!/as! 等)
#   - release-gate.rb: 扫工程配置 (pbxproj / entitlements / privacy manifest) 的 release 必选项
#
# 使用:
#   ruby scripts/release-gate.rb
#
# 退出码:
#   0 = PASS (所有 gate 通过)
#   1 = FAIL (列出失败项)
#
# 设计原则 (V6.95.0):
#   - 全部基于 grep / ruby 内置, 无外部依赖 (跟项目 zero-dep 约束一致)
#   - 每条 check 独立, 一行说明原因 + 修复指引
#   - 可在 CI (macos-latest) 和本地预检共用

require "pathname"

REPO_ROOT = Pathname.new(__dir__).join("..").expand_path
PBXPROJ = REPO_ROOT.join("ImageGallery.xcodeproj", "project.pbxproj")
ENTITLEMENTS = REPO_ROOT.join("ImageGallery", "ImageGallery.entitlements")
PRIVACY_MANIFEST = REPO_ROOT.join("ImageGallery", "PrivacyInfo.xcprivacy")
GITHUB_WORKFLOW = REPO_ROOT.join(".github", "workflows", "release.yml")

Check = Struct.new(:id, :title, :why, :fix, :block, keyword_init: true)

checks = []
findings = []

def add_check(checks, **kwargs, &block)
  checks << Check.new(**kwargs, block: block)
end

# ---- pbxproj 配置解析 ----
#
# 门禁只对 Release 侧提要求。Debug 允许关掉 App Sandbox 与 Hardened Runtime：
# 本仓库没有开发团队描述文件，构建走 ad-hoc 签名，而 ad-hoc + App Sandbox 会让
# app 启动即 SIGTRAP，测试宿主也注入不进去——那是本地完全跑不了测试的根因。
# 真正需要沙盒与硬化的，是要公证、要上架的那份 Release 产物。
def build_configurations(content)
  content
    .scan(%r{/\* (Debug|Release) \*/ = \{\n\t\t\tisa = XCBuildConfiguration;\n\t\t\tbuildSettings = \{(.*?)\n\t\t\t\};}m)
    .map { |name, body| [name, body] }
end

def release_configurations(content)
  build_configurations(content).select { |name, _| name == "Release" }
end

def setting(config_body, key)
  config_body[/^\s*#{Regexp.escape(key)} = ([^;]+);/, 1]
end

# ---- Gate 1: App Sandbox 启用（Release） ----
add_check(checks,
  id: "C1-sandbox-enabled",
  title: "App Sandbox 启用 (Release ENABLE_APP_SANDBOX = YES)",
  why: "App Sandbox 关闭 = 裸跑, Mac App Store 上架必拒, 公证后 Gatekeeper 仍可能误判",
  fix: "Release 配置 ENABLE_APP_SANDBOX = YES, 并让 Release 的 entitlements 文件含 com.apple.security.app-sandbox"
) do
  if !PBXPROJ.exist?
    findings << "  缺失文件: #{PBXPROJ.relative_path_from(REPO_ROOT)}"
    next
  end
  content = PBXPROJ.read
  sandbox_configs = release_configurations(content).select { |_, body| body.include?("ENABLE_APP_SANDBOX") }
  if sandbox_configs.empty?
    findings << "  Release 配置中无 ENABLE_APP_SANDBOX 字段 (默认 NO, Mac App Store 必拒)"
  else
    sandbox_configs.each do |_, body|
      value = setting(body, "ENABLE_APP_SANDBOX")
      findings << "  Release 配置 ENABLE_APP_SANDBOX = #{value} (上架产物必须为 YES)" unless value == "YES"
    end
  end

  release_entitlements = release_configurations(content)
    .map { |_, body| setting(body, "CODE_SIGN_ENTITLEMENTS") }
    .compact
    .map { |path| REPO_ROOT.join(path) }
    .select(&:exist?)
  if release_entitlements.empty?
    findings << "  Release 未配置有效的 CODE_SIGN_ENTITLEMENTS (沙盒声明必须来自 entitlements 文件)"
  else
    release_entitlements.each do |file|
      next if file.read.include?("com.apple.security.app-sandbox")

      findings << "  #{file.relative_path_from(REPO_ROOT)} 缺少 com.apple.security.app-sandbox"
    end
  end
end

# ---- Gate 2: Hardened Runtime 启用（Release） ----
add_check(checks,
  id: "C2-hardened-runtime-enabled",
  title: "Hardened Runtime 启用 (Release ENABLE_HARDENED_RUNTIME = YES)",
  why: "Hardened Runtime 是公证前提条件 - xcrun notarytool submit 在 NO 时拒收",
  fix: "Release 配置 ENABLE_HARDENED_RUNTIME = YES (Debug 可关, 否则测试包无法注入)"
) do
  if !PBXPROJ.exist?
    findings << "  缺失文件: #{PBXPROJ.relative_path_from(REPO_ROOT)}"
    next
  end
  content = PBXPROJ.read
  hardening_configs = release_configurations(content).select { |_, body| body.include?("ENABLE_HARDENED_RUNTIME") }
  if hardening_configs.empty?
    findings << "  Release 配置中无 ENABLE_HARDENED_RUNTIME 字段 (默认 NO, 公证必拒)"
  else
    hardening_configs.each do |_, body|
      value = setting(body, "ENABLE_HARDENED_RUNTIME")
      findings << "  Release 配置 ENABLE_HARDENED_RUNTIME = #{value} (公证产物必须为 YES)" unless value == "YES"
    end
  end
end

# ---- Gate 3: Hardened Runtime 不得关闭 library validation ----
add_check(checks,
  id: "C3-library-validation-enabled",
  title: "Hardened Runtime 保持 library validation",
  why: "没有经签名的外部动态代码需求时，关闭 library validation 会扩大进程可加载代码的边界",
  fix: "从 ImageGallery.entitlements 移除 com.apple.security.cs.disable-library-validation；不要以 AppleScript 字典为由添加该例外"
) do
  if !ENTITLEMENTS.exist?
    next
  end
  if ENTITLEMENTS.read.include?("<key>com.apple.security.cs.disable-library-validation</key>")
    findings << "  ImageGallery.entitlements 禁用了 library validation"
  end
end

# ---- Gate 4: Entitlements 文件存在 + pbxproj 引用 ----
add_check(checks,
  id: "C1-entitlements-file",
  title: "ImageGallery.entitlements 存在 + pbxproj CODE_SIGN_ENTITLEMENTS 引用",
  why: "App Sandbox 启用后必须配 entitlements 文件 - 缺了 = 第一次文件访问就 crash",
  fix: "创建 ImageGallery/ImageGallery.entitlements, pbxproj 加 CODE_SIGN_ENTITLEMENTS = ImageGallery/ImageGallery.entitlements"
) do
  if !ENTITLEMENTS.exist?
    findings << "  缺失文件: #{ENTITLEMENTS.relative_path_from(REPO_ROOT)}"
  end
  if PBXPROJ.exist? && !PBXPROJ.read.include?("CODE_SIGN_ENTITLEMENTS = ImageGallery/ImageGallery.entitlements")
    findings << "  pbxproj 缺少 CODE_SIGN_ENTITLEMENTS = ImageGallery/ImageGallery.entitlements"
  end
end

# ---- Gate 5: Privacy Manifest 存在 ----
add_check(checks,
  id: "C5-privacy-manifest",
  title: "PrivacyInfo.xcprivacy 存在",
  why: "App Store 2024-05 后上架强制 - 缺 privacy manifest 直接拒审",
  fix: "创建 ImageGallery/PrivacyInfo.xcprivacy (Xcode 16 file-system-synced 自动打包)"
) do
  if !PRIVACY_MANIFEST.exist?
    findings << "  缺失文件: #{PRIVACY_MANIFEST.relative_path_from(REPO_ROOT)}"
  end
end

# ---- Gate 6: Notarization CI workflow 存在 ----
add_check(checks,
  id: "C4-notarization-ci",
  title: "Notarization CI workflow 存在",
  why: "无 CI = 每次手动跑 xcrun notarytool, 容易漏 + 公证 ticket 散落",
  fix: "创建 .github/workflows/release.yml (tag v* 触发, xcodebuild archive + notarytool submit + staple)"
) do
  if !GITHUB_WORKFLOW.exist?
    findings << "  缺失文件: #{GITHUB_WORKFLOW.relative_path_from(REPO_ROOT)}"
    next
  end
  content = GITHUB_WORKFLOW.read
  required = {
    "macos runner"    => /runs-on:\s*macos-(?:latest|\d+)/,
    "tag 触发 v*"     => /tags:\s*\n\s*-\s*['"]v\*['"]/m,
    "archive 步骤"     => /xcodebuild[\s\S]*?\barchive\b/,
    "notarytool 提交"  => /xcrun notarytool submit/,
    "stapler 装订"     => /xcrun stapler staple/,
  }
  required.each do |label, regex|
    findings << "  release.yml 缺: #{label}" unless content =~ regex
  end
end

# ---- Gate 6: release.yml 直接验证 CI 发布凭据 ----
add_check(checks,
  id: "C8-releaseyml-check_team",
  title: "release.yml 显式验证发布 secrets 与临时钥匙串",
  why: "Team ID、Developer ID 证书或公证凭据缺失时必须在 archive 前明确失败；临时钥匙串必须使用已初始化密码",
  fix: "在 release.yml 验证 6 个发布 secrets，以 APPLE_TEAM_ID 驱动 DEVELOPMENT_TEAM，并为临时钥匙串生成密码"
) do
  if !GITHUB_WORKFLOW.exist?
    next
  end
  content = GITHUB_WORKFLOW.read
  required_secrets = %w[
    APPLE_TEAM_ID APPLE_ID APPLE_ID_PASSWORD APPLE_CERT_P12_BASE64
    APPLE_CERT_P12_PASSWORD APP_SIGNING_IDENTITY
  ]
  # Validate the actual step, not just the presence of strings anywhere in the
  # file: removing the step must not keep this gate green.
  credentials_step = content[/^[ \t]*- name:\s*Verify release credentials\b.*?(?=^[ \t]*- name:|\z)/m]
  if credentials_step.nil?
    findings << "  release.yml 缺少 Verify release credentials 步骤"
  else
    # 逐个判空。两种写法都接受：缺一项就失败（旧的），或整组缺席时降级成
    # ad-hoc 发布、部分缺失则失败（新的）。共同点必须是循环里逐个检查
    # ${!name}，而不是只抽查一两个变量。
    emptiness_checked = ['if [ -z "${!name}" ]', 'if [ -n "${!name}" ]'].any? do |pattern|
      credentials_step.include?(pattern)
    end
    findings << "  凭据校验步骤未逐个检查空值" unless emptiness_checked
    findings << "  凭据校验步骤缺少失败路径" unless credentials_step.include?("exit 1")
    required_secrets.each do |secret|
      findings << "  凭据校验步骤未列出 secret: #{secret}" unless credentials_step.include?(secret)
    end
  end
  findings << "  release.yml 未以 APPLE_TEAM_ID 写入 team output" unless content.include?('echo "team=$APPLE_TEAM_ID"')
  findings << "  release.yml 未生成临时钥匙串密码" unless content.include?("KEYCHAIN_PASSWORD=$(openssl rand -base64 32)")
  findings << "  release.yml 未将临时钥匙串密码传给 partition-list" unless content.include?('-k "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"')
  findings << "  release.yml dry run 仍可能创建 GitHub Release" unless content.include?("github.event.inputs.dry_run != 'true'")
end

# ---- Gate 7: release workflow input safety ----
add_check(checks,
  id: "C9-release-input-safety",
  title: "release.yml validates release inputs before shell use",
  why: "Tag 名和 workflow_dispatch 输入属于不可信 CI 数据；直接嵌入 shell 会在持有 Apple 凭据的步骤形成命令注入边界",
  fix: "dry_run 使用 boolean input；先用 env 接收并验证 tag，再只使用 release_input 的安全 artifact_name 输出"
) do
  if !GITHUB_WORKFLOW.exist?
    next
  end
  content = GITHUB_WORKFLOW.read
  run_blocks = content.scan(/^[ \t]*run:\s*\|\s*\n((?:^[ \t]{10,}.*\n?)*)/).flatten
  unsafe_expressions = ["${{ github.ref_name }}", "${{ github.event.inputs.dry_run }}"]

  findings << "  release.yml dry_run 未声明为 boolean input" unless content.match?(/dry_run:\s*\n(?:[ \t]+.*\n)*?[ \t]+type:\s*boolean/)
  findings << "  release.yml 缺少 release input 验证步骤" unless content.include?("id: release_input") && content.include?("RELEASE_REF_NAME: ${{ github.ref_name }}")
  findings << "  release.yml 缺少严格 release tag 格式验证" unless content.include?("^v[0-9]+(\\.[0-9]+){2}")
  findings << "  release.yml 未要求分支手动发布启用 dry_run" unless content.include?("Manual releases from a branch must enable dry_run")
  findings << "  release.yml 未使用已验证的 artifact_name 输出" unless content.include?("RELEASE_ARTIFACT_NAME: ${{ steps.release_input.outputs.artifact_name }}")
  unsafe_expressions.each do |expression|
    findings << "  release.yml 将 #{expression} 直接嵌入 run shell" if run_blocks.any? { |block| block.include?(expression) }
  end
end

# ---- Gate 8: third-party Actions must be immutable in the release path ----
add_check(checks,
  id: "C10-release-action-pinning",
  title: "Release workflow pins third-party Actions and scopes write token",
  why: "可变 action tag 可被上游重指向；全局 contents: write 会让构建与公证阶段不必要地持有写 token",
  fix: "所有 uses: 固定为完整 commit SHA；release job 保持 contents: read，仅 publish-release job 拥有 contents: write"
) do
  if !GITHUB_WORKFLOW.exist?
    next
  end
  # Cover every workflow, not just the release path: CI jobs hold the same
  # checkout token and can be repointed by an upstream mutable tag.
  workflow_files = (
    [GITHUB_WORKFLOW] + (REPO_ROOT / ".github" / "workflows").glob("*.yml")
  ).uniq
  workflow_files.each do |workflow|
    workflow_content = workflow.read
    action_refs = workflow_content.scan(/^\s*uses:\s*([^\s#]+)/).flatten
    action_refs.each do |reference|
      findings << "  #{workflow.basename} action 未固定完整 SHA: #{reference}" unless reference.match?(/@[0-9a-f]{40}\z/)
    end
  end
  content = GITHUB_WORKFLOW.read
  findings << "  release.yml 顶层权限未收敛为 contents: read" unless content.match?(/^permissions:\s*\n\s+contents:\s+read\s*$/)
  publish_job = content[/^  publish-release:\n.*?(?=^  \S|\z)/m]
  unless publish_job&.include?("contents: write") && publish_job.include?("softprops/action-gh-release@")
    findings << "  release.yml 未将 GitHub Release 写权限隔离到 publish-release job"
  end
  findings << "  publish-release 未通过 job output 使用已验证的 artifact_name" unless publish_job&.include?("needs.release.outputs.artifact_name")
end

# ---- Gate 8: pbxproj 结构完整 (括号平衡) ----
add_check(checks,
  id: "pbxproj-structure",
  title: "pbxproj 括号平衡 (手编不会破坏结构)",
  why: "pbxproj 是 NextStep plist 格式 - 括号不平衡 = Xcode 打开崩溃",
  fix: "用 PlistBuddy 验证, 或 git diff 检视最近的结构改动"
) do
  if !PBXPROJ.exist?
    next
  end
  content = PBXPROJ.read
  pairs = {"{" => "}", "(" => ")", "[" => "]"}
  stack = []
  in_string = false
  i = 0
  while i < content.length
    c = content[i]
    if c == '"' && content[i - 1] != "\\"
      in_string = !in_string
    elsif !in_string
      if pairs.key?(c)
        stack << [c, i]
      elsif pairs.value?(c)
        if stack.empty? || stack.last[0] != pairs.key(c)
          findings << "  pbxproj 括号不平衡 @ offset #{i}: 收到 #{c.inspect}"
          break
        end
        stack.pop
      end
    end
    i += 1
  end
  unless stack.empty?
    findings << "  pbxproj 括号未闭合: 剩余栈底=#{stack.first.inspect}"
  end
end

# ---- Gate 9: SwiftUI builder body items 计数 ≤ 10 (C6 候选 — V-9 实施) ----
add_check(checks,
  id: "C6-swiftui-view-complexity",
  title: "SwiftUI View 复杂度检查 (@ToolbarContentBuilder / @ViewBuilder body items ≤ 10 + View 表达式 chained modifier ≤ 25)",
  why: "SwiftUI buildBlock overload 只支持 C0...C9 (10 args), body 超 10 顶层 items Swift 编译器报误导错 'Extra arguments at positions #11, #12, #13'. 25+ chained View modifier 让 type-check 推断超时, 报 'The compiler is unable to type-check this expression in reasonable time'. V-9 hotfix #10 修 toolbarContent 13 items, hotfix #11 修 contentBodyModifiers 30 chained modifier + .task 闭包 25 statements.",
  fix: "超 10 items 时拆 Group { } / 拆 helper func. 25+ chained modifier 时拆 view extension method. 复杂 .task / .onAppear 闭包拆 private static helper."
) do
  lint_script = REPO_ROOT.join("scripts", "swiftui-builder-lint.py")
  if !lint_script.exist?
    findings << "  缺失文件: scripts/swiftui-builder-lint.py"
    next
  end
  # 只把 lint 的 stdout 当作 findings；stderr 里的 Python SyntaxWarning
  # 不是 SwiftUI 复杂度问题，混进来会虚增失败数、掩盖真实条数。
  lint_output = `python3 #{lint_script.to_s} 2>/dev/null`
  lint_status = $?.exitstatus
  if lint_status != 0
    if lint_output.strip.empty?
      findings << "  swiftui-builder-lint.py 退出码 #{lint_status} 但没有 stdout 输出，请直接运行脚本排查"
    else
      lint_output.each_line do |line|
        line = line.chomp
        findings << "  #{line}" unless line.empty?
      end
    end
  end
end

# ---- Run all checks ----
checks.each do |chk|
  before = findings.size
  chk.block.call
  passed = findings.size == before
  marker = passed ? "[OK]" : "[X]"
  puts "#{marker} #{chk.id} - #{chk.title}"
  unless passed
    puts "      Why: #{chk.why}"
    puts "      Fix: #{chk.fix}"
  end
end

puts
if findings.empty?
  puts "All #{checks.size} release gates PASS"
  exit 0
else
  puts "#{findings.size} release gate failures:"
  findings.each { |f| puts f }
  puts
  puts "Re-run after fix: ruby scripts/release-gate.rb"
  exit 1
end
