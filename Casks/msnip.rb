cask "msnip" do
  arch arm: "arm64", intel: "x86_64"

  version "1.1.7"
  sha256 arm:   "b84fec22d031e3cfbb0bb46a1dccd5a51aeac6b70ca7711dc0aaf6d4d973552e",
         intel: "c939a6cdfb6595dbe9589e95eab734bfe904db24eb85ad93d01b09de5aadaa6d"

  url "https://github.com/xy-tuoren/MSnip/releases/download/v#{version}/MSnip-v#{version}-macOS-#{arch}.zip"
  name "MSnip"
  name "麦截"
  desc "Screenshot, annotation, pinning, recording, OCR and translation tool"
  homepage "https://github.com/xy-tuoren/MSnip"

  depends_on macos: :sonoma

  app "MSnip.app"

  postflight_steps do
    run "/usr/bin/xattr",
        args:           ["-dr", "com.apple.quarantine", "{{appdir}}/MSnip.app"],
        writable_paths: ["MSnip.app"],
        writable_base:  :appdir
  end

  zap trash: [
    "~/Library/Application Support/MSnip",
    "~/Library/Caches/top.xy.msnip",
    "~/Library/LaunchAgents/top.xy.msnip.launch.plist",
  ]
end
