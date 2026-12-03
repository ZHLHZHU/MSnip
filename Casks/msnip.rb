cask "msnip" do
  arch arm: "arm64", intel: "x86_64"

  version "1.1.3"
  sha256 arm:   "90e46079295628522c946317337a1aef60391070320098e853c9381ff455a5a0",
         intel: "be2af30171d9563761dc1f4423152ec85f26344d64e750e1f5863b5c27d9ffd9"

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
